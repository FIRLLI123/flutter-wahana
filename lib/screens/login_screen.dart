import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../config/app_version.dart';
import '../theme/wahana_colors.dart';
import '../widgets/dots_loading_view.dart';
import '../widgets/login_background_view.dart';
import '../widgets/neu_box.dart';
import '../widgets/slime_view.dart';
import '../widgets/wahana_icons.dart';
import 'dashboard_screen.dart';

/// Port 1:1 dari LoginActivity.java & activity_login.xml:
/// - Background kontur hidup + maskot Slime maroon interaktif
/// - Mata Slime selalu melirik titik sentuh layar & posisi kursor teks Email/Password
/// - Toggle lihat/sembunyikan password (Slime mengintip sebelah mata)
/// - Animasi goyang (shake) saat error & selebrasi confetti saat login sukses ke VPS.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  static const int _successCelebrationMs = 1300;
  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$',
  );

  final LoginBackgroundController _bgController = LoginBackgroundController();
  final SlimeController _slimeController = SlimeController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();

  final GlobalKey _emailFieldKey = GlobalKey();
  final GlobalKey _passwordFieldKey = GlobalKey();
  final Stopwatch _typingClock = Stopwatch()..start();

  late final AnimationController _shakeController;
  late final Animation<double> _shakeAnimation;
  bool _shakeEmailBox = false;
  bool _shakePasswordBox = false;

  bool _passwordVisible = false;
  bool _rememberMe = true;
  bool _isSubmitting = false;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _shakeAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -12.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -12.0, end: 12.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 12.0, end: -9.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -9.0, end: 9.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 9.0, end: -4.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -4.0, end: 4.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 4.0, end: 0.0), weight: 1),
    ]).animate(_shakeController);

    _emailFocus.addListener(_onFocusChanged);
    _passwordFocus.addListener(_onFocusChanged);
    _loadSavedCredentials();
  }

  Future<void> _loadSavedCredentials() async {
    final saved = await SessionManager.getSavedCredentials();
    if (!mounted) return;
    setState(() {
      _rememberMe = saved.rememberMe;
      if (saved.rememberMe) {
        if (saved.email.isNotEmpty && _emailController.text.isEmpty) {
          _emailController.text = saved.email;
        }
        if (saved.password.isNotEmpty && _passwordController.text.isEmpty) {
          _passwordController.text = saved.password;
        }
      }
    });
  }

  void _onFocusChanged() {
    if (_isSubmitting) return;
    _syncSlimeToFocus();
    if (_emailFocus.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _lookAtTextFieldCursor(_emailFieldKey, _emailController, false);
      });
    } else if (_passwordFocus.hasFocus && _passwordVisible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _lookAtTextFieldCursor(_passwordFieldKey, _passwordController, false);
      });
    }
  }

  void _syncSlimeToFocus() {
    if (_emailFocus.hasFocus) {
      _slimeController.setBaseMode(SlimeMode.user);
      _slimeController.setMode(SlimeMode.user);
    } else if (_passwordFocus.hasFocus) {
      _slimeController.setBaseMode(SlimeMode.pass);
      _slimeController.setMode(SlimeMode.pass);
      _slimeController.setPeek(_passwordVisible);
    } else {
      _slimeController.setBaseMode(SlimeMode.idle);
      _slimeController.setMode(SlimeMode.idle);
    }
  }

  void _lookAtTextFieldCursor(
    GlobalKey fieldKey,
    TextEditingController textController,
    bool obscured,
  ) {
    if (!mounted || obscured) return;
    final RenderBox? rb =
        fieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (rb == null || !rb.hasSize || !rb.attached) return;

    final Offset topLeft = rb.localToGlobal(Offset.zero);
    final String text = textController.text;
    final int selOffset = textController.selection.isValid
        ? textController.selection.extentOffset.clamp(0, text.length)
        : text.length;

    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text.substring(0, selOffset),
        style: const TextStyle(fontSize: 14.0),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    final double caretX =
        (topLeft.dx + tp.width.clamp(0.0, rb.size.width)).toDouble();
    final double caretY = topLeft.dy + rb.size.height * 0.5;
    _slimeController.lookAtGlobal(Offset(caretX, caretY));
  }

  void _clearFocusOutside() {
    if (_isSubmitting) return;
    if (_emailFocus.hasFocus || _passwordFocus.hasFocus) {
      FocusScope.of(context).unfocus();
      _syncSlimeToFocus();
    }
  }

  void _togglePasswordVisibility() {
    if (_isSubmitting) return;
    setState(() {
      _passwordVisible = !_passwordVisible;
    });
    _slimeController.setPeek(_passwordVisible);
    if (_passwordVisible && _passwordFocus.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _lookAtTextFieldCursor(_passwordFieldKey, _passwordController, false);
      });
    }
  }

  void _clearInlineError() {
    if (_errorMessage.isNotEmpty) {
      setState(() => _errorMessage = '');
    }
  }

  void _triggerError({
    required String message,
    required bool isEmailField,
  }) {
    setState(() {
      _errorMessage = message;
      _shakeEmailBox = isEmailField;
      _shakePasswordBox = !isEmailField;
    });

    if (isEmailField) {
      _emailFocus.requestFocus();
    } else {
      _passwordFocus.requestFocus();
    }

    _syncSlimeToFocus();
    _slimeController.setMode(SlimeMode.error);
    _bgController.pulse();

    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!disableAnimations) {
      _shakeController.forward(from: 0.0);
    }
  }

  Future<void> _attemptLogin({bool forceLogin = false}) async {
    if (_isSubmitting) return;

    final String email = _emailController.text.trim();
    final String password = _passwordController.text;

    if (email.isEmpty) {
      _triggerError(message: WahanaStrings.errorUser, isEmailField: true);
      return;
    }

    if (!_emailRegex.hasMatch(email)) {
      _triggerError(
        message: WahanaStrings.errorEmailFormat,
        isEmailField: true,
      );
      return;
    }

    if (password.isEmpty) {
      _triggerError(message: WahanaStrings.errorPin, isEmailField: false);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _errorMessage = '';
      _isSubmitting = true;
    });

    try {
      final result = await ApiClient.login(
        email: email,
        password: password,
        forceLogin: forceLogin,
      );
      if (!mounted) return;

      await SessionManager.saveLoginSession(
        result.token,
        result.profile,
        menus: result.menus,
      );
      await SessionManager.saveCredentials(
        email: email,
        password: password,
        rememberMe: _rememberMe,
      );
      if (!mounted) return;

      setState(() {
        // Kembalikan teks "Masuk" sambil memutar selebrasi Slime persis versi Native
      });
      _slimeController.setMode(SlimeMode.success);
      _bgController.pulse();

      final bool disableAnimations =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      final int delayMs = disableAnimations ? 200 : _successCelebrationMs;

      await Future<void>.delayed(Duration(milliseconds: delayMs));
      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 300),
          pageBuilder: (_, __, ___) => const DashboardScreen(),
          transitionsBuilder: (_, animation, __, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      );
    } on ApiFailure catch (err) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      if (err.canForceLogin && !forceLogin) {
        final bool confirmed = await _showForceLoginDialog(
          activeDevice: err.activeDevice,
          activeSince: err.activeSince,
          fallbackMessage: err.message,
        );
        if (confirmed && mounted) {
          await _attemptLogin(forceLogin: true);
        }
        return;
      }
      _triggerError(
        message: err.message,
        isEmailField: err.field.toLowerCase() == 'email',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _triggerError(
        message: 'Terjadi kesalahan: $e',
        isEmailField: true,
      );
    }
  }

  Future<bool> _showForceLoginDialog({
    required String activeDevice,
    required String activeSince,
    required String fallbackMessage,
  }) async {
    final String deviceLabel =
        activeDevice.trim().isNotEmpty ? activeDevice.trim() : 'perangkat lain';
    final String sincePart =
        activeSince.trim().isNotEmpty ? ' (${activeSince.trim()})' : '';

    final bool? confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1F4),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFECDD6)),
                ),
                child: const Icon(
                  Icons.devices_other_rounded,
                  color: Color(0xFF9E193E),
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Akun Aktif di Perangkat Lain',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          content: activeDevice.trim().isNotEmpty
              ? Text.rich(
                  TextSpan(
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: Color(0xFF475569),
                    ),
                    children: [
                      const TextSpan(text: 'Akun ini sedang login di '),
                      TextSpan(
                        text: deviceLabel,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      if (sincePart.isNotEmpty) TextSpan(text: sincePart),
                      const TextSpan(
                        text:
                            '. Keluarkan perangkat lama untuk masuk di perangkat ini?',
                      ),
                    ],
                  ),
                )
              : Text(
                  fallbackMessage,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: Color(0xFF475569),
                  ),
                ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF475569),
              ),
              child: const Text(
                'Batal',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF9E193E),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              child: const Text(
                'Keluarkan & Masuk',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );

    return confirmed == true;
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _bgController.dispose();
    _slimeController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _typingClock.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool showDotsLoading =
        _isSubmitting && _slimeController.mode != SlimeMode.success;

    return Scaffold(
      backgroundColor: WahanaColors.bg,
      resizeToAvoidBottomInset: true,
      body: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (ev) {
          if (!_isSubmitting) _slimeController.lookAtGlobal(ev.position);
        },
        onPointerMove: (ev) {
          if (!_isSubmitting) _slimeController.lookAtGlobal(ev.position);
        },
        onPointerHover: (ev) {
          if (!_isSubmitting) _slimeController.lookAtGlobal(ev.position);
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            LoginBackgroundView(controller: _bgController),
            SafeArea(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _clearFocusOutside,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(20.0),
                          child: Center(
                            child: ConstrainedBox(
                              constraints:
                                  const BoxConstraints(maxWidth: 400.0),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  // Maskot Slime interaktif
                                  SlimeView(controller: _slimeController),

                                  const SizedBox(height: 8.0),
                                  const _VeloForceShimmerBrand(),
                                  const SizedBox(height: 5.0),
                                  const Text(
                                    WahanaStrings.loginSub,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12.0,
                                      color: WahanaColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 16.0),

                                  // Input Email (inset, tinggi 50 dp)
                                  AnimatedBuilder(
                                    animation: _shakeAnimation,
                                    builder: (context, child) {
                                      return Transform.translate(
                                        offset: Offset(
                                          _shakeEmailBox
                                              ? _shakeAnimation.value
                                              : 0.0,
                                          0.0,
                                        ),
                                        child: child,
                                      );
                                    },
                                    child: NeuBox(
                                      style: NeuStyle.inset,
                                      radius: 16.0,
                                      height: 50.0,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 10.0,
                                        vertical: 6.0,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18.0,
                                      ),
                                      child: Row(
                                        children: [
                                          const WahanaIcon(
                                            WahanaIconType.user,
                                            size: 20.0,
                                            color: WahanaColors.maroon,
                                          ),
                                          const SizedBox(width: 12.0),
                                          Expanded(
                                            child: TextField(
                                              key: _emailFieldKey,
                                              controller: _emailController,
                                              focusNode: _emailFocus,
                                              enabled: !_isSubmitting,
                                              keyboardType:
                                                  TextInputType.emailAddress,
                                              textInputAction:
                                                  TextInputAction.next,
                                              autocorrect: false,
                                              style: const TextStyle(
                                                fontSize: 14.0,
                                                color: WahanaColors.ink,
                                              ),
                                              decoration: const InputDecoration(
                                                isDense: true,
                                                border: InputBorder.none,
                                                hintText:
                                                    WahanaStrings.hintUser,
                                                hintStyle: TextStyle(
                                                  fontSize: 14.0,
                                                  color: WahanaColors
                                                      .textSecondary,
                                                ),
                                              ),
                                              onTap: () {
                                                if (!_isSubmitting) {
                                                  WidgetsBinding.instance
                                                      .addPostFrameCallback(
                                                    (_) =>
                                                        _lookAtTextFieldCursor(
                                                      _emailFieldKey,
                                                      _emailController,
                                                      false,
                                                    ),
                                                  );
                                                }
                                              },
                                              onChanged: (_) {
                                                _clearInlineError();
                                                if (_isSubmitting) return;
                                                if (_emailFocus.hasFocus) {
                                                  _slimeController.setBaseMode(
                                                    SlimeMode.user,
                                                  );
                                                  _slimeController.setMode(
                                                    SlimeMode.user,
                                                  );
                                                  _slimeController.markTyping(
                                                    _typingClock
                                                            .elapsedMicroseconds /
                                                        1000000.0,
                                                  );
                                                  WidgetsBinding.instance
                                                      .addPostFrameCallback(
                                                    (_) =>
                                                        _lookAtTextFieldCursor(
                                                      _emailFieldKey,
                                                      _emailController,
                                                      false,
                                                    ),
                                                  );
                                                }
                                              },
                                              onSubmitted: (_) {
                                                _passwordFocus.requestFocus();
                                              },
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  // Input Password (inset, tinggi 50 dp + toggle mata)
                                  AnimatedBuilder(
                                    animation: _shakeAnimation,
                                    builder: (context, child) {
                                      return Transform.translate(
                                        offset: Offset(
                                          _shakePasswordBox
                                              ? _shakeAnimation.value
                                              : 0.0,
                                          0.0,
                                        ),
                                        child: child,
                                      );
                                    },
                                    child: NeuBox(
                                      style: NeuStyle.inset,
                                      radius: 16.0,
                                      height: 50.0,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 10.0,
                                        vertical: 6.0,
                                      ),
                                      padding: const EdgeInsets.only(
                                        left: 18.0,
                                        right: 4.0,
                                      ),
                                      child: Row(
                                        children: [
                                          const WahanaIcon(
                                            WahanaIconType.lock,
                                            size: 20.0,
                                            color: WahanaColors.maroon,
                                          ),
                                          const SizedBox(width: 12.0),
                                          Expanded(
                                            child: TextField(
                                              key: _passwordFieldKey,
                                              controller: _passwordController,
                                              focusNode: _passwordFocus,
                                              enabled: !_isSubmitting,
                                              obscureText: !_passwordVisible,
                                              textInputAction:
                                                  TextInputAction.done,
                                              autocorrect: false,
                                              enableSuggestions: false,
                                              style: const TextStyle(
                                                fontSize: 14.0,
                                                color: WahanaColors.ink,
                                              ),
                                              decoration: const InputDecoration(
                                                isDense: true,
                                                border: InputBorder.none,
                                                hintText: WahanaStrings.hintPin,
                                                hintStyle: TextStyle(
                                                  fontSize: 14.0,
                                                  color: WahanaColors
                                                      .textSecondary,
                                                ),
                                              ),
                                              onChanged: (_) {
                                                _clearInlineError();
                                                if (_isSubmitting) return;
                                                if (_passwordFocus.hasFocus) {
                                                  _slimeController.setBaseMode(
                                                    SlimeMode.pass,
                                                  );
                                                  _slimeController.setMode(
                                                    SlimeMode.pass,
                                                  );
                                                  if (_passwordVisible) {
                                                    WidgetsBinding.instance
                                                        .addPostFrameCallback(
                                                      (_) =>
                                                          _lookAtTextFieldCursor(
                                                        _passwordFieldKey,
                                                        _passwordController,
                                                        false,
                                                      ),
                                                    );
                                                  }
                                                }
                                              },
                                              onSubmitted: (_) =>
                                                  _attemptLogin(),
                                            ),
                                          ),
                                          Semantics(
                                            button: true,
                                            label: WahanaStrings.showPin,
                                            child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(24.0),
                                              onTap: _isSubmitting
                                                  ? null
                                                  : _togglePasswordVisibility,
                                              child: SizedBox(
                                                width: 48.0,
                                                height: 48.0,
                                                child: Center(
                                                  child: WahanaIcon(
                                                    _passwordVisible
                                                        ? WahanaIconType.eyeOff
                                                        : WahanaIconType.eye,
                                                    size: 20.0,
                                                    color: WahanaColors.ink,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  // Checkbox "Ingat saya" (Simpan email & password untuk login berikutnya)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      left: 16.0,
                                      right: 16.0,
                                      top: 2.0,
                                      bottom: 2.0,
                                    ),
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: _isSubmitting
                                          ? null
                                          : () {
                                              final bool next = !_rememberMe;
                                              setState(() => _rememberMe = next);
                                              if (!next) {
                                                SessionManager.saveCredentials(
                                                  email: '',
                                                  password: '',
                                                  rememberMe: false,
                                                );
                                              }
                                            },
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SizedBox(
                                            width: 22.0,
                                            height: 22.0,
                                            child: Checkbox(
                                              value: _rememberMe,
                                              onChanged: _isSubmitting
                                                  ? null
                                                  : (val) {
                                                      final bool next =
                                                          val ?? false;
                                                      setState(
                                                        () => _rememberMe = next,
                                                      );
                                                      if (!next) {
                                                        SessionManager
                                                            .saveCredentials(
                                                          email: '',
                                                          password: '',
                                                          rememberMe: false,
                                                        );
                                                      }
                                                    },
                                              activeColor: WahanaColors.maroon,
                                              checkColor: WahanaColors.white,
                                              side: const BorderSide(
                                                color: WahanaColors.textSecondary,
                                                width: 1.5,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(5.0),
                                              ),
                                              materialTapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                          ),
                                          const SizedBox(width: 8.0),
                                          const Text(
                                            'Ingat saya',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: WahanaColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  // Pesan error inline (min height 18 dp agar layout stabil)
                                  Container(
                                    width: double.infinity,
                                    constraints: const BoxConstraints(
                                      minHeight: 18.0,
                                    ),
                                    margin: const EdgeInsets.only(
                                      left: 26.0,
                                      right: 26.0,
                                      bottom: 2.0,
                                    ),
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      _errorMessage,
                                      style: const TextStyle(
                                        fontSize: 12.0,
                                        color: WahanaColors.maroon,
                                      ),
                                    ),
                                  ),

                                  // Tombol Masuk (50 dp permukaan + 11 dp gutter = 72 dp total)
                                  NeuBox(
                                    style: NeuStyle.accent,
                                    radius: 16.0,
                                    height: 72.0,
                                    width: double.infinity,
                                    interactive: true,
                                    enabled: !_isSubmitting,
                                    alignment: Alignment.center,
                                    onTap: _attemptLogin,
                                    child: showDotsLoading
                                        ? const DotsLoadingView(
                                            color: WahanaColors.white,
                                          )
                                        : const Text(
                                            WahanaStrings.btnLogin,
                                            style: TextStyle(
                                              fontSize: 15.0,
                                              fontWeight: FontWeight.w500,
                                              color: WahanaColors.white,
                                            ),
                                          ),
                                  ),
                                  const SizedBox(height: 12.0),
                                  Text(
                                    AppVersion.fullLabel,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 11.0,
                                      color: WahanaColors.textSecondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Judul merek "Velo Force" dengan logo resmi & animasi kilau cahaya diagonal halus (Opsi A).
class _VeloForceShimmerBrand extends StatefulWidget {
  const _VeloForceShimmerBrand();

  @override
  State<_VeloForceShimmerBrand> createState() => _VeloForceShimmerBrandState();
}

class _VeloForceShimmerBrandState extends State<_VeloForceShimmerBrand>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerCtrl;

  @override
  void initState() {
    super.initState();
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat();
  }

  @override
  void dispose() {
    _shimmerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool disableAnim =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final Widget brandRow = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 32.0,
          height: 32.0,
          padding: const EdgeInsets.all(3.0),
          decoration: BoxDecoration(
            color: WahanaColors.white,
            borderRadius: BorderRadius.circular(9.5),
            border: Border.all(
              color: WahanaColors.logoGreen.withValues(alpha: 0.28),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 8.0,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6.5),
            child: Image.asset(
              'assets/images/logo_wahana.png',
              fit: BoxFit.contain,
            ),
          ),
        ),
        const SizedBox(width: 9.0),
        const Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Velo ',
                style: TextStyle(
                  fontSize: 26.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.4,
                  height: 1.1,
                  color: WahanaColors.maroon,
                ),
              ),
              TextSpan(
                text: 'Force',
                style: TextStyle(
                  fontSize: 26.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.4,
                  height: 1.1,
                  color: WahanaColors.logoGreenDark,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (disableAnim) {
      return brandRow;
    }

    return AnimatedBuilder(
      animation: _shimmerCtrl,
      child: brandRow,
      builder: (context, child) {
        final double v = _shimmerCtrl.value;
        // Diam di 60% awal, lalu kilau cahaya melintas mulus di 40% akhir
        if (v < 0.60) {
          return child!;
        }
        final double t = Curves.easeInOut.transform((v - 0.60) / 0.40);
        final double slide = -1.4 + (t * 2.8);

        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(slide - 0.45, -0.5),
              end: Alignment(slide + 0.45, 0.5),
              colors: [
                Colors.transparent,
                Colors.white.withValues(alpha: 0.68),
                Colors.transparent,
              ],
              stops: const [0.0, 0.5, 1.0],
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }
}
