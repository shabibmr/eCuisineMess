/// Outgoing server of a well-known mail provider.
/// All of these use port 587 with STARTTLS.
const _hostsByDomain = {
  'gmail.com': 'smtp.gmail.com',
  'googlemail.com': 'smtp.gmail.com',
  'outlook.com': 'smtp-mail.outlook.com',
  'hotmail.com': 'smtp-mail.outlook.com',
  'live.com': 'smtp-mail.outlook.com',
  'yahoo.com': 'smtp.mail.yahoo.com',
  'icloud.com': 'smtp.mail.me.com',
  'me.com': 'smtp.mail.me.com',
  'mac.com': 'smtp.mail.me.com',
  'zoho.com': 'smtp.zoho.com',
  'zohomail.com': 'smtp.zoho.com',
  'aol.com': 'smtp.aol.com',
};

const smtpPresetPort = 587;

/// Server for [email]'s domain, or null when the provider is not known.
String? smtpHostForEmail(String email) {
  final at = email.lastIndexOf('@');
  if (at < 1) return null;
  return _hostsByDomain[email.substring(at + 1).trim().toLowerCase()];
}

/// True when [host] came from the list above, so it is safe to replace.
bool isPresetSmtpHost(String host) =>
    _hostsByDomain.containsValue(host.trim().toLowerCase());
