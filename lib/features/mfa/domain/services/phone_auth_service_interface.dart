/// PhoneAuthServiceInterface - Interface for phone authentication services
abstract class PhoneAuthServiceInterface {
  /// Send OTP to phone number
  Future<void> sendOtp(String phoneNumber);

  /// Verifies an SMS one-time password for the supplied phone number through the phone authentication service.
  Future<bool> verifyOtp(String phone, String otp);

  /// Check if phone is verified
  Future<bool> isPhoneVerified();

  /// Get stored phone number
  Future<String?> getPhoneNumber();
}
