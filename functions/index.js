const {defineSecret} = require("firebase-functions/params");
const {onCall, HttpsError} = require("firebase-functions/v2/https");

const geminiApiKey = defineSecret("GEMINI_API_KEY");
const models = [
  "gemini-3-flash-preview",
  "gemini-3.5-flash-lite",
  "gemini-3.1-flash-lite",
  "gemini-flash-latest",
];

const systemInstruction = `
You are an expert Central Subanen (SIL ISO 639-3: syb) linguist and translator.
Rules for accurate translation:
1. Ground every translation in the provided SIL Central Subanen Dictionary entries whenever a matching word or root exists. Do not invent Subanen words when an attested SIL word is provided.
2. Distinguish Central Subanen (syb) from Cebuano/Visayan and Tagalog. Use authentic Central Subanen vocabulary (e.g., gompia "good", gendaw "day", tubig "water", balay "house", kan "eat", inum "drink", angay "go", dini "here", ditu "there", enda "no/not", aku "I", ika "you", ita "we incl.", ami "we excl.", ilan "they", yen "he/she").
3. Account for Central Subanen affixes when analyzing or inflecting verbs: mig-/min- (completed), mog-/m- (non-past), peg- (progressive/gerund), ki-/ka- (stative), -en/-an (patient/locative focus).
4. Always provide natural, idiomatic translations across all three fields: "subanen", "filipino" (Tagalog), and "english".
5. Respond ONLY with valid JSON matching the requested schema.
`;

exports.translateWithAi = onCall(
    {secrets: [geminiApiKey], timeoutSeconds: 60, memory: "256MiB"},
    async (request) => {
      if (!request.auth) {
        throw new HttpsError("unauthenticated", "Sign in to use AI translation.");
      }

      const {query, direction, dialect, dictionaryContext, submittedBy} =
        request.data || {};
      if (typeof query !== "string" || !query.trim() || query.length > 1000) {
        throw new HttpsError("invalid-argument", "Enter a phrase of up to 1000 characters.");
      }
      if (typeof direction !== "string" || direction.length > 80) {
        throw new HttpsError("invalid-argument", "A valid translation direction is required.");
      }
      if (!Array.isArray(dictionaryContext) || dictionaryContext.length > 24) {
        throw new HttpsError("invalid-argument", "Invalid dictionary context.");
      }

      const contextLines = dictionaryContext.map((entry) => {
        if (!entry || typeof entry !== "object") {
          throw new HttpsError("invalid-argument", "Invalid dictionary entry.");
        }
        const subanen = safeText(entry.subanen, 200);
        const english = safeText(entry.english, 300);
        const filipino = safeText(entry.filipino, 300);
        const pos = safeText(entry.partOfSpeech, 80);
        if (!subanen) {
          throw new HttpsError("invalid-argument", "Invalid dictionary entry.");
        }
        return `- ${subanen}${pos ? ` [${pos}]` : ""} | English: ${english}${filipino ? ` | Tagalog: ${filipino}` : ""}`;
      }).join("\n");

      const dialectLine = typeof dialect === "string" && dialect && dialect !== "All" ?
        `Target variety / filter: Central Subanen (${dialect.slice(0, 80)})` :
        "Target variety: Central Subanen (SIL syb, Sindangan / Zamboanga del Norte)";
      const prompt = `
Translation direction: ${direction}
${dialectLine}
User input: "${query.trim()}"

SIL Central Subanen Dictionary reference entries:
${contextLines || "(No direct matches in local SIL dictionary; translate using Central Subanen grammar and vocabulary.)"}

Respond ONLY with valid JSON matching this exact schema:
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

      const apiKey = geminiApiKey.value();
      let generated;
      for (const model of models) {
        const response = await fetch(
            `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
            {
              method: "POST",
              headers: {
                "Content-Type": "application/json",
                "x-goog-api-key": apiKey,
              },
              body: JSON.stringify({
                systemInstruction: {parts: [{text: systemInstruction}]},
                contents: [{parts: [{text: prompt}]}],
                generationConfig: {
                  temperature: 0,
                  responseMimeType: "application/json",
                  maxOutputTokens: 1200,
                },
              }),
            },
        );

        if (response.status === 404) continue;
        if (!response.ok) {
          console.error("Gemini request failed with status", response.status);
          throw new HttpsError("unavailable", "AI translation is temporarily unavailable.");
        }

        const result = await response.json();
        const text = result.candidates?.[0]?.content?.parts?.[0]?.text;
        if (typeof text !== "string" || !text.trim()) {
          throw new HttpsError("unavailable", "AI returned an empty translation.");
        }
        try {
          generated = JSON.parse(text.trim().replace(/^```json\s*/, "").replace(/\s*```$/, ""));
        } catch {
          throw new HttpsError("unavailable", "AI returned an invalid translation response.");
        }
        break;
      }

      if (!generated) {
        throw new HttpsError("unavailable", "No compatible AI model is available.");
      }

      return {
        ...generated,
        submittedBy: typeof submittedBy === "string" ? submittedBy.slice(0, 100) : "",
      };
    },
);

function safeText(value, maxLength) {
  return typeof value === "string" ? value.trim().slice(0, maxLength) : "";
}