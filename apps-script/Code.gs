// Luminote AI Proxy - Google Apps Script
//
// DEPLOYMENT:
// 1. Go to https://script.google.com and create a new project.
// 2. Replace the default file contents with this file.
// 3. In Project Settings, add ONE script property:
//      OPENAI_API_KEY = your key from https://platform.openai.com/api-keys
//    Optional fallback:
//      GEMINI_API_KEY = your key from https://aistudio.google.com
// 4. Deploy -> New deployment -> Web app
// 5. Execute as: Me
// 6. Who has access: Anyone
// 7. Copy the Web app URL into lib/services/ai_config.dart as kAiProxyUrl

const OPENAI_URL = 'https://api.openai.com/v1/chat/completions';
const OPENAI_MODEL = 'gpt-4o-mini';
const GEMINI_URL =
  'https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent';

function doGet(e) {
  const prompt = (e?.parameter?.prompt || '').toString().trim();
  if (!prompt) {
    return jsonResponse(
      {
        ok: true,
        message: 'Luminote AI proxy is running. Use POST with JSON {"prompt":"..."}.',
      },
      200,
    );
  }

  return doPost({ postData: { contents: JSON.stringify({ prompt }) } });
}

function doPost(e) {
  try {
    const openAiKey = PropertiesService.getScriptProperties().getProperty('OPENAI_API_KEY');
    const apiKey = PropertiesService.getScriptProperties().getProperty('GEMINI_API_KEY');
    if (!openAiKey && !apiKey) {
      return jsonResponse({ error: 'Server not configured. Contact the app developer.' }, 503);
    }

    const body = JSON.parse(e.postData.contents || '{}');
    const prompt = (body.prompt || '').toString().trim();
    if (!prompt) {
      return jsonResponse({ error: 'Missing or empty prompt.' }, 400);
    }

    const response = openAiKey
      ? callOpenAI_(openAiKey, prompt)
      : callGemini_(apiKey, prompt);

    const status = response.getResponseCode();
    const data = JSON.parse(response.getContentText() || '{}');
    const text = openAiKey
      ? extractOpenAIText_(data)
      : data?.candidates?.[0]?.content?.parts?.[0]?.text || '';

    if (status !== 200) {
      return jsonResponse({ error: `AI returned status ${status}. Try again.` }, 502);
    }
    if (!text) {
      return jsonResponse({ error: 'Empty response from AI. Try again.' }, 502);
    }

    return jsonResponse({ text }, 200);
  } catch (err) {
    return jsonResponse({ error: 'AI proxy failed. Check deployment and try again.' }, 500);
  }
}

function callOpenAI_(apiKey, prompt) {
  return UrlFetchApp.fetch(OPENAI_URL, {
    method: 'post',
    contentType: 'application/json',
    muteHttpExceptions: true,
    headers: {
      Authorization: `Bearer ${apiKey}`,
    },
    payload: JSON.stringify({
      model: OPENAI_MODEL,
      messages: [
        {
          role: 'system',
          content: 'You are a helpful study assistant for students. Give clear, accurate, concise answers.',
        },
        {
          role: 'user',
          content: prompt,
        },
      ],
      temperature: 0.7,
      max_tokens: 1024,
    }),
  });
}

function callGemini_(apiKey, prompt) {
  return UrlFetchApp.fetch(`${GEMINI_URL}?key=${apiKey}`, {
    method: 'post',
    contentType: 'application/json',
    muteHttpExceptions: true,
    payload: JSON.stringify({
      contents: [{ parts: [{ text: prompt }] }],
      generationConfig: { temperature: 0.7, maxOutputTokens: 1024 },
    }),
  });
}

function extractOpenAIText_(data) {
  const content = data?.choices?.[0]?.message?.content;
  if (typeof content === 'string') return content;
  if (Array.isArray(content)) {
    return content
      .map((item) => item?.text || item?.value || '')
      .join('')
      .trim();
  }
  return '';
}

function jsonResponse(payload, status) {
  return ContentService
    .createTextOutput(JSON.stringify(payload))
    .setMimeType(ContentService.MimeType.JSON);
}
