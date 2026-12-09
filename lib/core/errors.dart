const _messages = <String, String>{
  'OFFLINE': 'No internet connection — please try again.',
  'SESSION_EXPIRED': 'Your session ended — please log in again.',
  'BAD_PIN': 'Wrong PIN.',
  'NOT_REGISTERED': 'This number is not registered in any chit.',
  'LOCKED': 'Too many wrong PINs — try again in 15 minutes.',
  'BAD_LOGIN': 'Wrong email or password.',
  'PHONE_EXISTS': 'Another member already has this phone number.',
  'BAD_PHONE': 'Enter a 10-digit mobile number.',
  'BAD_PIN_FORMAT': 'PIN must be 4 to 6 digits.',
  'NAME_REQUIRED': 'Enter a name.',
  'ORG_REQUIRED': 'Enter your chit group or business name.',
  'IS_WINNER': "This member has already won — they can't be removed.",
  'DRAWS_STARTED': 'Draws have started — edit members one by one instead.',
  'PLAN_LOCKED': 'Draws have started — draw dates, winners per draw and first month are locked.',
  'NOT_OPEN': 'Open the draw room first.',
  'ALL_WINNERS_DRAWN': 'All winners for this draw are already drawn.',
  'STILL_SPINNING': 'Wait for the wheel to stop.',
  'NO_ELIGIBLE': 'No members left in the pot.',
  'HAS_WINNERS': 'Winners are already drawn — publish the result instead.',
  'NEED_WINNERS': 'Draw all winners first.',
  'ALL_DONE': 'All draws are complete.',
  'WEAK_PASSWORD': 'Password must be at least 8 characters.',
  'OLD_QR': "This is an old Aadhaar QR without UIDAI's signature. Download a fresh e-Aadhaar or use the Aadhaar app.",
  'NOT_AADHAAR': "That QR isn't an Aadhaar Secure QR. Scan the large QR on your Aadhaar card or e-Aadhaar.",
  'ALREADY_VERIFIED': 'Your Aadhaar is already verified.',
  'BAD_FILE': "That file can't be used — try another photo.",
  'BAD_NUMBER': 'Check the Aadhaar number.',
  'OWNER_ONLY': 'Only the owner can do this.',
  'BAD_EMAIL': 'Enter a valid email address.',
  'EMAIL_EXISTS': 'An account with this email already exists — log in instead.',
  'CANT_REMOVE_OWNER': "The owner account can't be changed here.",
  'CHIT_NOT_FOUND': 'That chit no longer exists.',
  'BAD_DATES': 'Enter draw dates between 1 and 28.',
  'BAD_PLAN': 'Check the amounts — monthly above 0, term 1–120 months, winners 1–20.',
  'CHIT_HAS_DRAWS': "This chit has draws or an open live room, so it can't be deleted.",
  'ALREADY_IN_CHIT': 'This person is already in this chit.',
  'NOT_IN_CHIT': "This member isn't in this chit.",
  'NO_MEMBERS': 'Add members to this chit first.',
  'OTHER_ORGANISER': 'This member was registered by another organiser, so only they can change these details.',
  'TOO_MANY_CHITS': 'You have reached the limit of 50 chits.',
  'TRY_LATER': 'Too many sign-ups right now — please try again in a while.',
  'BILL_OVERDUE': "This chit's Kitty bill is overdue — pay it in Settings → Billing to start the live draw.",
  'BILL_NOT_DUE': 'This bill is already paid or being checked.',
  'NOT_ADMIN': 'Only SBNApps admins can do this.',
  'SERVER_ERROR': 'Something went wrong on our side — please try again.',
};

class ApiException implements Exception {
  ApiException(this.code);
  final String code;
  String get message => _messages[code] ?? _messages['SERVER_ERROR']!;
  @override
  String toString() => message;
}

String errText(Object e) => e is ApiException ? e.message : (_messages['SERVER_ERROR']!);
