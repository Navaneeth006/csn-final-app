// Single source for the active Firebase project. The values come from
// csn_live/firebase_defines.json. Environment variables can override them.
const fs = require('fs');
const path = require('path');

function loadFirebaseConfig({ requireApiKey = false } = {}) {
  const file = path.join(__dirname, '..', 'firebase_defines.json');
  let defines = {};
  if (fs.existsSync(file)) {
    defines = JSON.parse(fs.readFileSync(file, 'utf8'));
  }
  const project = (process.env.CSN_FB_PROJECT_ID || defines.CSN_FB_PROJECT_ID || '').trim();
  const apiKey = (
    process.env.CSN_FB_API_KEY ||
    defines.CSN_FB_WEB_API_KEY ||
    defines.CSN_FB_API_KEY ||
    ''
  ).trim();
  if (!project) {
    throw new Error('Set CSN_FB_PROJECT_ID in csn_live/firebase_defines.json first.');
  }
  if (requireApiKey && !apiKey) {
    throw new Error('Set CSN_FB_API_KEY in csn_live/firebase_defines.json first.');
  }
  return { project, apiKey };
}

module.exports = { loadFirebaseConfig };
