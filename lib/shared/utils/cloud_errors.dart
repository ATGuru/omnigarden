/// Friendly copy when Supabase cannot be reached. The garden stays usable.
const cloudUnreachableMessage =
    'OmniGarden could not reach the online account service. Your garden is still saved on this phone, and you can keep using the app.';

const cloudSignInFailedMessage =
    'Could not sign in. Check the email and password, then try again.';

bool isCloudUnreachable(Object error) {
  final text = error.toString().toLowerCase();
  return text.contains('socket') ||
      text.contains('failed host lookup') ||
      text.contains('network') ||
      text.contains('connection') ||
      text.contains('timed out') ||
      text.contains('timeout') ||
      text.contains('clientexception') ||
      text.contains('xmlhttprequest') ||
      text.contains('unavailable') ||
      text.contains('502') ||
      text.contains('503') ||
      text.contains('504');
}

String friendlyCloudError(Object error, {String fallback = cloudSignInFailedMessage}) {
  if (isCloudUnreachable(error)) return cloudUnreachableMessage;
  final text = error.toString().replaceFirst('Exception: ', '').trim();
  if (text.isEmpty) return fallback;
  if (text.toLowerCase().contains('invalid login')) {
    return 'That email or password did not match. Try again, or reset the password.';
  }
  if (text.toLowerCase().contains('already registered') ||
      text.toLowerCase().contains('already been registered')) {
    return 'That email already has an account. Sign in instead.';
  }
  if (text.toLowerCase().contains('email not confirmed')) {
    return 'Confirm the email we sent, then sign in.';
  }
  return text;
}
