// Luminote AI Proxy — Node.js / Express (Render deployment)
// Accepts POST {"prompt":"..."} → returns {"text":"..."}
//
// DEPLOY STEPS:
//   1. Push this folder (or the whole repo) to GitHub.
//   2. On render.com: New → Web Service → connect your repo.
//   3. Set Root Directory to "render-server" (or leave blank if repo root).
//   4. Build Command:  npm install
//   5. Start Command:  node server.js
//   6. Add env var:    GEMINI_API_KEY = <your key from aistudio.google.com>
//   7. Copy the Render URL and paste it into lib/services/ai_config.dart as kAiProxyUrl.

import express from 'express';
import cors from 'cors';

const app = express();
const PORT = process.env.PORT || 3000;

const GEMINI_URL =
  'https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent';

app.use(cors());
app.use(express.json());

app.post('/', async (req, res) => {
  const { prompt } = req.body ?? {};

  if (!prompt || typeof prompt !== 'string' || prompt.trim().length === 0) {
    return res.status(400).json({ error: 'Missing or empty prompt.' });
  }

  const apiKey = process.env.GEMINI_API_KEY;
  if (!apiKey) {
    return res.status(503).json({ error: 'Server not configured. Contact the app developer.' });
  }

  let geminiRes;
  try {
    geminiRes = await fetch(`${GEMINI_URL}?key=${apiKey}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        contents: [{ parts: [{ text: prompt.trim() }] }],
        generationConfig: { temperature: 0.7, maxOutputTokens: 1024 },
      }),
    });
  } catch {
    return res.status(502).json({ error: 'Could not reach AI service. Try again.' });
  }

  if (!geminiRes.ok) {
    return res.status(502).json({ error: `AI returned status ${geminiRes.status}. Try again.` });
  }

  const data = await geminiRes.json();
  const text = data?.candidates?.[0]?.content?.parts?.[0]?.text ?? '';

  if (!text) {
    return res.status(502).json({ error: 'Empty response from AI. Try again.' });
  }

  return res.json({ text });
});

app.listen(PORT, () => console.log(`Luminote AI proxy listening on port ${PORT}`));
