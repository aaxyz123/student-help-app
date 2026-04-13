/// URL of your deployed shared AI proxy.
/// This can be a Google Apps Script web app or any other HTTPS endpoint
/// that accepts POST {"prompt":"..."} and returns {"text":"..."}.
///
/// For the bundled Google Apps Script option, deploy apps-script/Code.gs as a
/// web app and paste the resulting URL below.
const String kAiProxyUrl = 'https://script.google.com/macros/s/AKfycbz8bSOYeB0UMBumHje0onCVPNHhIOS0RPf-VhT7FI4fRU545fgX9zAvK1nnJqOnNdWQ/exec';