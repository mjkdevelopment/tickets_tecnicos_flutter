import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'webview_screen.dart';

const String kPanelBaseUrl = 'https://majestiksolutions.pythonanywhere.com/tickets/';

class OnboardingScreen extends StatefulWidget {
  final String? fcmToken;

  const OnboardingScreen({super.key, required this.fcmToken});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with SingleTickerProviderStateMixin {
  final PageController _pageController = PageController();
  final TextEditingController _usernameController = TextEditingController();
  
  bool _isRegistering = false;
  String? _registerErrorMessage;
  int _currentStep = 0;

  @override
  void dispose() {
    _pageController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
      setState(() {
        _currentStep++;
      });
    }
  }

  Future<void> _registerDeviceOnServer() async {
    final username = _usernameController.text.trim();

    if (username.isEmpty || widget.fcmToken == null) {
      setState(() {
        _registerErrorMessage = 'Escribe el nombre de usuario válido.';
      });
      return;
    }

    setState(() {
      _isRegistering = true;
      _registerErrorMessage = null;
    });

    try {
      final url = Uri.parse(
        'https://majestiksolutions.pythonanywhere.com/api/register-device/',
      );

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': username,
          'fcm_token': widget.fcmToken,
        }),
      );

      if (!mounted) return;

      if (response.statusCode >= 200 && response.statusCode < 300) {
        // Exito
        await _markAsEnrolled();
        _nextStep(); // Ir a la pantalla de exito
        
        // Esperar 2 segundos y redirigir
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const WebViewScreen(initialUrl: kPanelBaseUrl)),
            );
          }
        });
      } else {
        setState(() {
          _registerErrorMessage = '❌ Error (${response.statusCode}): ${response.body}';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _registerErrorMessage = '❌ Error de conexión: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isRegistering = false;
        });
      }
    }
  }

  Future<void> _markAsEnrolled() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_enrolled', true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAF9), // stone-50 background
      body: SafeArea(
        child: Column(
          children: [
            // Header Indicator
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(3, (index) {
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    height: 8,
                    width: _currentStep == index ? 24 : 8,
                    decoration: BoxDecoration(
                      color: _currentStep == index ? Colors.orange.shade500 : Colors.orange.shade100,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(), // Deshabilitar scroll manual
                children: [
                  _buildStep1Welcome(),
                  _buildStep2Enrollment(),
                  _buildStep3Success(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep1Welcome() {
    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: Colors.orange.shade500,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.orange.withAlpha(102),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: const Center(
              child: Icon(Icons.confirmation_number_rounded, color: Colors.white, size: 48),
            ),
          ),
          const SizedBox(height: 32),
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.black87),
              children: [
                const TextSpan(text: 'MJK'),
                TextSpan(text: 'Sync', style: TextStyle(color: Colors.orange.shade500)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Bienvenido a la nueva experiencia. Enlaza tu dispositivo para recibir notificaciones instantáneas de soporte.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.black54, height: 1.5),
          ),
          const SizedBox(height: 48),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade500,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              onPressed: _nextStep,
              child: const Text('Comenzar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep2Enrollment() {
    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Vincular Dispositivo',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          const Text(
            'Ingresa tu usuario registrado en la plataforma para asociar este teléfono con tu cuenta.',
            style: TextStyle(fontSize: 16, color: Colors.black54, height: 1.4),
          ),
          const SizedBox(height: 32),
          TextField(
            controller: _usernameController,
            decoration: InputDecoration(
              labelText: 'Nombre de Usuario',
              hintText: 'ej. alex, malvin, erick',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.black.withAlpha(20)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.orange.shade500, width: 2),
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (_registerErrorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _registerErrorMessage!,
                style: TextStyle(color: Colors.red.shade700, fontSize: 13),
              ),
            ),
            const SizedBox(height: 24),
          ],
          SizedBox(
            height: 56,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade500,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              onPressed: _isRegistering ? null : _registerDeviceOnServer,
              icon: _isRegistering
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.link_rounded),
              label: Text(
                _isRegistering ? 'Procesando...' : 'Enlazar Ahora',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 32),
          // Developer Token hidden in accordion
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              iconColor: Colors.orange.shade300,
              collapsedIconColor: Colors.black26,
              title: Row(
                children: [
                  Icon(Icons.developer_mode_rounded, size: 16, color: Colors.orange.shade400),
                  const SizedBox(width: 8),
                  const Text(
                    'Opciones de Desarrollador',
                    style: TextStyle(fontSize: 12, color: Colors.black54, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Token FCM (Notificaciones Push):',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.orange),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        widget.fcmToken ?? 'Obteniendo token...',
                        style: const TextStyle(fontSize: 10, color: Colors.black87),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep3Success() {
    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: const Duration(milliseconds: 600),
            curve: Curves.elasticOut,
            builder: (context, value, child) {
              return Transform.scale(
                scale: value,
                child: child,
              );
            },
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: Colors.green.shade500,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.green.withAlpha(102),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(Icons.check_rounded, color: Colors.white, size: 60),
            ),
          ),
          const SizedBox(height: 32),
          const Text(
            '¡Dispositivo Enlazado!',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.black87),
          ),
          const SizedBox(height: 16),
          const Text(
            'Todo está listo. Redirigiendo al panel de control...',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.black54),
          ),
          const SizedBox(height: 48),
          const CircularProgressIndicator(color: Colors.orange),
        ],
      ),
    );
  }
}
