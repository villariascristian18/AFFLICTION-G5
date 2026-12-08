const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");

const geminiApiKey = defineSecret("GEMINI_API_KEY");
const models = [
  "gemini-3-flash-preview",
  "gemini-3.5-flash-lite",
  "gemini-3.1-flash-lite",
  "gemini-flash-latest",
];

const systemInstruction = `
You are an expert Central Subanen (SIL ISO 639-3: syb) linguist and translator.
Rules:
1. Ground translations in the provided SIL Central Subanen Dictionary entries whenever a matching word or root exists. Do not invent words when an attested entry is provided.
2. Distinguish Central Subanen from Cebuano/Visayan and Tagalog. Use authentic vocabulary (e.g. gompia "good", gendaw "day", tubig "water", balay "house", kan "eat", inum "drink", angay "go", dini "here", ditu "there", enda "no/not", aku "I", ika "you", ita "we inclusive", ami "we exclusive", ilan "they", yen "he/she").
3. Account for Central Subanen affixes: mig-/min- (completed), mog-/m- (non-past), peg- (progressive/gerund), ki-/ka- (stative), and -en/-an (patient/locative focus).
4. Provide natural translations in Subanen, Filipino, and English.
5. Return only valid JSON matching the requested schema.
`;

function text(value, field, maxLength) {
  if (typeof value !== "string" || value.trim().length === 0 || value.length > maxLength) {
    throw new HttpsError("invalid-argument", `Invalid ${field}.`);
  }
  return value.trim();
}

function optionalText(value, maxLength) {
  return typeof value === "string" ? value.trim().slice(0, maxLength) : "";
}

function cleanResult(value) {
  if (typeof value !== "string") return "";
  return value.trim().slice(0, 2000);
}

exports.translateWithGemini = onCall(
  {
    region: "us-central1",
    timeoutSeconds: 40,
    maxInstances: 3,
    secrets: [geminiApiKey],
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in to use AI translation.");
    }

    const query = text(request.data?.query, "query", 1000);
    const direction = text(request.data?.direction, "direction", 80);
    const dialect = optionalText(request.data?.dialect, 80) || "All";
    const entries = Array.isArray(request.data?.dictionaryContext)
      ? request.data.dictionaryContext.slice(0, 24)
      : [];
    const contextLines = entries
      .map((entry) => {
        const subanen = optionalText(entry?.subanen, 160);
        if (!subanen) return "";
        const partOfSpeech = optionalText(entry?.partOfSpeech, 60);
        const english = optionalText(entry?.english, 160);
        const filipino = optionalText(entry?.filipino, 160);
        const pos = partOfSpeech ? ` [${partOfSpeech}]` : "";
        const englishText = english ? ` | English: ${english}` : "";
        const filipinoText = filipino ? ` | Tagalog: ${filipino}` : "";
        return `- ${subanen}${pos}${englishText}${filipinoText}`;
      })
      .filter(Boolean)
      .join("\n");
    const dialectLine = dialect === "All"
      ? "Target variety: Central Subanen (SIL syb, Sindangan / Zamboanga del Norte)"
      : `Target variety / filter: Central Subanen (${dialect})`;
    const prompt = `
Translation direction: ${direction}
${dialectLine}
User input: "${query}"

SIL Central Subanen Dictionary reference entries:
${contextLines || "(No direct matches in local SIL dictionary; translate using Central Subanen grammar and vocabulary.)"}

Respond only with valid JSON matching this schema:
{
  "subanen": "Accurate Central Subanen word or sentence",
  "phonetic": "/syllabic·pronunciation/",
  "filipino": "Accurate Tagalog/Filipino translation",
  "english": "Accurate English translation",
  "partOfSpeech": "Noun | Verb | Adjective | Adverb | Pronoun | Phrase | Expression",
  "meaning": "Concise definition, root breakdown if affixed, and usage note",
  "exampleSubanen": "Natural example sentence in Central Subanen",
  "exampleFilipino": "Tagalog translation of the example",
  "exampleEnglish": "English translation of the example",
  "culturalNote": "Brief Central Subanen (syb) usage or dialect note"
}
`;

    for (const model of models) {
      const url = new URL(
        `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
      );
      url.searchParams.set("key", geminiApiKey.value());

      let response;
      try {
        response = await fetch(url, {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            systemInstruction: { parts: [{ text: systemInstruction }] },
            contents: [{ parts: [{ text: prompt }] }],
            generationConfig: {
              temperature: 0,
              responseMimeType: "application/json",
            },
          }),
          signal: AbortSignal.timeout(30000),
        });
      } catch {
        throw new HttpsError("unavailable", "AI translation service is unavailable.");
      }

      if (response.status === 404) continue;
      if (!response.ok) {
        throw new HttpsError("unavailable", "AI translation request failed.");
      }

      let body;
      try {
        body = await response.json();
      } catch {
        throw new HttpsError("internal", "AI returned an invalid response.");
      }
      const rawText = body?.candidates?.[0]?.content?.parts?.[0]?.text;
      if (typeof rawText !== "string" || !rawText.trim()) {
        throw new HttpsError("internal", "AI returned an empty response.");
      }

      let parsed;
      try {
        const cleaned = rawText
          .trim()
          .replace(/^```json\s*/i, "")
          .replace(/^```\s*/, "")
          .replace(/\s*```$/, "")
          .trim();
        parsed = JSON.parse(cleaned);
      } catch {
        throw new HttpsError("internal", "AI returned malformed translation data.");
      }
      if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
        throw new HttpsError("internal", "AI returned malformed translation data.");
      }

      return {
        subanen: cleanResult(parsed.subanen),
        phonetic: cleanResult(parsed.phonetic),
        filipino: cleanResult(parsed.filipino),
        english: cleanResult(parsed.english),
        partOfSpeech: cleanResult(parsed.partOfSpeech),
        meaning: cleanResult(parsed.meaning),
        exampleSubanen: cleanResult(parsed.exampleSubanen),
        exampleFilipino: cleanResult(parsed.exampleFilipino),
        exampleEnglish: cleanResult(parsed.exampleEnglish),
        culturalNote: cleanResult(parsed.culturalNote),
      };
    }

    throw new HttpsError("unavailable", "No supported AI model is available.");
  },
);
