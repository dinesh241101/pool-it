const OPENWA_BASE_URL = (process.env.OPENWA_BASE_URL || 'http://localhost:2785').replace(/\/+$/, '');
const OPENWA_SESSION_ID = process.env.OPENWA_SESSION_ID || 'default';
const OPENWA_API_KEY = process.env.OPENWA_API_KEY || '';

async function sendWhatsAppText(phoneDigits, text) {
  const chatId = `${phoneDigits}@c.us`;

  const response = await fetch(
    `${OPENWA_BASE_URL}/api/sessions/${OPENWA_SESSION_ID}/messages/send-text`,
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        ...(OPENWA_API_KEY ? { 'X-API-Key': OPENWA_API_KEY } : {}),
      },
      body: JSON.stringify({ chatId, text }),
    }
  );

  if (!response.ok) {
    const body = await response.text();
    throw new Error(`OpenWA send-text failed (${response.status}): ${body}`);
  }

  return response.json();
}

// Lightweight reachability probe for the WhatsApp gateway. Does not send a
// message. Used by the deep health check so a silently unreachable gateway
// (e.g. the localhost default on a serverless host) is visible.
async function checkOpenWa(timeoutMs = 5000) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const response = await fetch(`${OPENWA_BASE_URL}/api/sessions`, {
      headers: OPENWA_API_KEY ? { 'X-API-Key': OPENWA_API_KEY } : {},
      signal: controller.signal,
    });
    return { reachable: true, status: response.status, ok: response.status < 500 };
  } catch (err) {
    const reason = err?.name === 'AbortError' ? 'timeout' : 'unreachable';
    return { reachable: false, ok: false, reason };
  } finally {
    clearTimeout(timer);
  }
}

module.exports = { sendWhatsAppText, checkOpenWa };
