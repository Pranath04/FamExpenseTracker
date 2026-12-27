import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../data/firebase_store.dart';
import '../data/models.dart';
import 'home_screen.dart';

/// Sign in, then create or join a family, then the app itself.
class AccountGate extends StatefulWidget {
  const AccountGate({super.key});

  @override
  State<AccountGate> createState() => _AccountGateState();
}

class _AccountGateState extends State<AccountGate> {
  final _users = FirebaseAuth.instance.authStateChanges();

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: _users,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const _Loading();
      }
      final user = snapshot.data;
      return user == null
          ? const SignInScreen()
          : _FamilyGate(key: ValueKey(user.uid), uid: user.uid);
    },
  );
}

class _FamilyGate extends StatefulWidget {
  const _FamilyGate({super.key, required this.uid});

  final String uid;

  @override
  State<_FamilyGate> createState() => _FamilyGateState();
}

class _FamilyGateState extends State<_FamilyGate> {
  late final _membership = FamilyMembership(
    FirebaseFirestore.instance,
    widget.uid,
  );
  late final _familyId = _membership.familyId();
  FirebaseStore? _store;

  @override
  Widget build(BuildContext context) => StreamBuilder<String?>(
    stream: _familyId,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const _Loading(
          message: 'Could not load your family. Please restart the app.',
        );
      }
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const _Loading(message: 'Connecting…');
      }
      final id = snapshot.data;
      if (id == null) return FamilySetupScreen(membership: _membership);
      if (_store?.familyId != id) {
        _store = FirebaseStore(
          db: FirebaseFirestore.instance,
          familyId: id,
          myId: widget.uid,
          onSignOut: FirebaseAuth.instance.signOut,
        );
      }
      return HomeScreen(key: ValueKey(id), store: _store!);
    },
  );
}

class _Loading extends StatelessWidget {
  const _Loading({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          const CircularProgressIndicator(),
          if (message != null) Text(message!),
        ],
      ),
    ),
  );
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isNew = false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message;
    try {
      message = await action();
    } on FirebaseAuthException catch (e) {
      message = switch (e.code) {
        'invalid-email' => 'That email address does not look right.',
        'user-not-found' ||
        'wrong-password' ||
        'invalid-credential' => 'Wrong email or password.',
        'email-already-in-use' =>
          'This email already has an account. Sign in instead.',
        'weak-password' => 'Use a password of at least 6 characters.',
        'network-request-failed' => 'No internet connection.',
        'too-many-requests' => 'Too many attempts. Try again in a while.',
        _ => e.message ?? 'Something went wrong.',
      };
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
    });
  }

  void _submit() {
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _message = 'Enter your email and password.');
      return;
    }
    final auth = FirebaseAuth.instance;
    _run(() async {
      _isNew
          ? await auth.createUserWithEmailAndPassword(
              email: email,
              password: password,
            )
          : await auth.signInWithEmailAndPassword(
              email: email,
              password: password,
            );
      return null;
    });
  }

  void _resetPassword() {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _message = 'Enter your email first.');
      return;
    }
    _run(() async {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      return 'If this email has an account, a reset link is on its way.';
    });
  }

  @override
  Widget build(BuildContext context) => _FormPage(
    title: _isNew ? 'Create your account' : 'Sign in',
    message: _message,
    children: [
      TextField(
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        decoration: const InputDecoration(labelText: 'Email'),
      ),
      TextField(
        controller: _password,
        obscureText: true,
        decoration: const InputDecoration(labelText: 'Password'),
        onSubmitted: (_) => _busy ? null : _submit(),
      ),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: Text(_isNew ? 'Create account' : 'Sign in'),
      ),
      TextButton(
        onPressed: _busy ? null : () => setState(() => _isNew = !_isNew),
        child: Text(
          _isNew ? 'I already have an account' : 'New here? Create an account',
        ),
      ),
      if (!_isNew)
        TextButton(
          onPressed: _busy ? null : _resetPassword,
          child: const Text('Forgot password?'),
        ),
    ],
  );
}

class FamilySetupScreen extends StatefulWidget {
  const FamilySetupScreen({super.key, required this.membership});

  final FamilyMembership membership;

  @override
  State<FamilySetupScreen> createState() => _FamilySetupScreenState();
}

class _FamilySetupScreenState extends State<FamilySetupScreen> {
  final _name = TextEditingController();
  final _family = TextEditingController();
  final _code = TextEditingController();
  String _occupation = occupations.first;
  bool _joining = false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _name.dispose();
    _family.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final target = (_joining ? _code : _family).text.trim();
    if (name.isEmpty || target.isEmpty) {
      setState(() => _message = 'Fill in every box.');
      return;
    }
    if (_joining && FamilyMembership.cleanCode(target).length != 10) {
      setState(() => _message = 'The family code has 10 letters and numbers.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message;
    try {
      _joining
          ? await widget.membership.join(target, name, _occupation)
          : await widget.membership.create(target, name, _occupation);
    } on TimeoutException {
      message = 'No answer from the server. Check your internet connection.';
    } on FirebaseException catch (e) {
      message = switch (e.code) {
        'permission-denied' when _joining =>
          'That code is wrong, or the family is closed to new members.',
        'unavailable' => 'No internet connection.',
        _ => e.message ?? 'Something went wrong.',
      };
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) => _FormPage(
    title: 'Your family',
    message: _message,
    children: [
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('Start new')),
          ButtonSegment(value: true, label: Text('Join')),
        ],
        selected: {_joining},
        onSelectionChanged: (s) => setState(() => _joining = s.first),
      ),
      if (_joining)
        TextField(
          controller: _code,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Family code',
            helperText: 'It is on the Family tab of the person who started it',
          ),
        )
      else
        TextField(
          controller: _family,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'Family name'),
        ),
      TextField(
        controller: _name,
        maxLength: 40,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Your name'),
      ),
      OccupationField(
        value: _occupation,
        onChanged: (v) => setState(() => _occupation = v),
      ),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: Text(_joining ? 'Join family' : 'Start family'),
      ),
      TextButton(
        onPressed: _busy ? null : FirebaseAuth.instance.signOut,
        child: const Text('Sign out'),
      ),
    ],
  );
}

class OccupationField extends StatelessWidget {
  const OccupationField({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    initialValue: value,
    decoration: const InputDecoration(labelText: 'Occupation'),
    items: [
      for (final o in occupations) DropdownMenuItem(value: o, child: Text(o)),
    ],
    onChanged: (v) => onChanged(v!),
  );
}

class _FormPage extends StatelessWidget {
  const _FormPage({required this.title, required this.children, this.message});

  final String title;
  final String? message;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Text(
                'Family Expenses',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(title, style: Theme.of(context).textTheme.headlineMedium),
              ...children,
              if (message != null) Text(message!, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    ),
  );
}
