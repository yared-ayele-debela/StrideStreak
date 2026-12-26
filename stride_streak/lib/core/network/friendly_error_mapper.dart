import 'app_exception.dart';

/// Maps known API error codes and [AppException] types to friendly,
/// human-readable copy across all feature repositories and screens.
abstract final class FriendlyErrorMapper {
  static String messageFor(AppException error, {String? contextHint}) {
    final code = (error.code ?? '').toUpperCase();

    if (error is RateLimitException || code == 'RATE_LIMITED') {
      return 'Slow down a little';
    }

    if (error is ConflictException) {
      if (contextHint == 'cheer' || code.contains('CHEER')) {
        return 'Already sent today';
      }
      return error.message;
    }

    if (error is ForbiddenException) {
      if (contextHint == 'profile') {
        return 'This account is private.';
      }
      return error.message;
    }

    if (error is NotFoundException) {
      if (contextHint == 'profile') {
        return 'This walker profile could not be found.';
      }
      return error.message;
    }

    if (error is NetworkException) {
      return 'You appear to be offline. Please try again shortly.';
    }

    return error.message;
  }

  static bool isAlreadyCheeredError(AppException error) {
    return error is ConflictException ||
        (error.code ?? '').toUpperCase().contains('CHEER');
  }

  static bool isPrivateOrBlockedProfileError(AppException error) {
    return error is ForbiddenException || error is NotFoundException;
  }
}
