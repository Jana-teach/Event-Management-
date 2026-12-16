import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'models/user_session.dart';
import 'screens/auth/login_screen.dart';
import 'screens/manager/manager_shell.dart';
import 'screens/organizer/organizer_shell.dart';
import 'screens/user/user_shell.dart';
import 'state/app_controller.dart';
import 'state/controller_scope.dart';

void main() {
  runApp(const EventPulseApp());
}

class EventPulseApp extends StatefulWidget {
  const EventPulseApp({
    super.key,
    this.controller,
  });

  final AppController? controller;

  @override
  State<EventPulseApp> createState() => _EventPulseAppState();
}

class _EventPulseAppState extends State<EventPulseApp> {
  late final AppController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? AppController();
    if (_ownsController) {
      _controller.init();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ControllerScope(
      controller: _controller,
      child: MaterialApp(
        title: 'EventPulse',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const _RootRouter(),
      ),
    );
  }
}

class _RootRouter extends StatelessWidget {
  const _RootRouter();

  @override
  Widget build(BuildContext context) {
    final controller = ControllerScope.of(context);

    if (controller.isInitializing) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppColors.primaryBlue),
              SizedBox(height: 14),
              Text(
                'Loading your workspace...',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    final session = controller.session;
    if (session == null) {
      return const LoginScreen();
    }

    switch (session.role) {
      case UserRole.user:
        return const UserShell();
      case UserRole.organizer:
        return const OrganizerShell();
      case UserRole.manager:
        return const ManagerShell();
      case UserRole.unknown:
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Unable to recognize account permissions.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: controller.logout,
                    child: const Text('Return to Sign In'),
                  ),
                ],
              ),
            ),
          ),
        );
    }
  }
}
