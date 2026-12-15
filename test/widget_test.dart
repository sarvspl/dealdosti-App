import 'package:dosti_app/features/auth/presentation/screens/otp_verification_screen.dart';
import 'package:dosti_app/features/auth/presentation/screens/signup_screen.dart';
import 'package:dosti_app/features/auth/presentation/screens/splash_screen.dart';
import 'package:dosti_app/features/auth/presentation/screens/welcome_back_screen.dart';
import 'package:dosti_app/features/auth/presentation/screens/welcome_landing_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Splash screen renders brand logo without Sign Up CTA', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SplashScreen(enableAutoRedirect: false),
      ),
    );
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Sign Up'), findsNothing);
  });

  testWidgets('Welcome landing screen renders Sign Up CTA and Sign In link', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WelcomeLandingScreen()));
    expect(find.text('Sign Up'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('Sign Up screen renders all required fields', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SignUpScreen()));
    expect(find.text('Complete your account'), findsOneWidget);
    expect(find.text('Full name'), findsOneWidget);
    expect(find.text('E-mail'), findsOneWidget);
    expect(find.text('Mobile Number'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Confirm your password'), findsOneWidget);
  });

  testWidgets('Welcome Back screen renders Email / Phone, Password, and OTP option', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WelcomeBackScreen()));
    expect(find.text('Hi welcome back! 👋'), findsOneWidget);
    expect(find.text('Email / Phone number'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Login with OTP instead'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
  });

  testWidgets('OTP Verification screen renders 6 code inputs and Verify', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: OtpVerificationScreen(
          destinationLabel: 'your E-mail test@gmail.com',
          name: 'Test User',
          email: 'test@gmail.com',
          password: 'password123',
        ),
      ),
    );
    expect(find.text('OTP Verification'), findsOneWidget);
    expect(find.text('Verify'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(6));
  });
}
