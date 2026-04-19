/// URL of your deployed shared AI proxy.
/// This can be a Google Apps Script web app or any other HTTPS endpoint
/// that accepts POST {"prompt":"..."} and returns {"text":"..."}.
///
/// For the bundled Google Apps Script option, deploy apps-script/Code.gs as a
/// web app and paste the resulting URL below.
const String kAiProxyUrl = 'https://script.google.com/macros/s/AKfycbxfiuwGY4NagDlYbWmQAXjChsjVSG-G4pYjLuxU0bC2RuYtF9ZzrHRzAmpEERdhiu-Z/exec';