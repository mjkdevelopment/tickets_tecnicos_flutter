import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;

/// Handler para mensajes en background (incluye teléfono bloqueado)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint('🔔 [BACKGROUND] Mensaje: ${message.messageId}');
}

// Plugin global de notificaciones locales
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

Future<void> _initLocalNotifications() async {
  const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');

  const initSettings = InitializationSettings(
    android: androidSettings,
  );

  await flutterLocalNotificationsPlugin.initialize(initSettings);
}

Future<void> _showForegroundNotification(RemoteMessage message) async {
  const androidDetails = AndroidNotificationDetails(
    'mjk_tickets_channel', // id del canal
    'MJK Tickets', // nombre del canal
    channelDescription: 'Notificaciones de tickets',
    importance: Importance.max,
    priority: Priority.high,
  );

  const notificationDetails = NotificationDetails(android: androidDetails);

  await flutterLocalNotificationsPlugin.show(
    message.hashCode,
    message.notification?.title ?? 'Nuevo ticket',
    message.notification?.body ?? 'Se ha creado un nuevo ticket',
    notificationDetails,
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializar Firebase
  await Firebase.initializeApp();

  // Registrar handler de mensajes en background
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // Inicializar notificaciones locales (para foreground)
  await _initLocalNotifications();

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  String? _token;
  final TextEditingController _usernameController = TextEditingController();
  bool _isRegistering = false;
  String? _registerMessage;

  @override
  void initState() {
    super.initState();
    _initFCM();
  }

  Future<void> _initFCM() async {
    final messaging = FirebaseMessaging.instance;

    // Pedir permisos (Android 13+ y iOS)
    await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // Obtener FCM token de este dispositivo
    final token = await messaging.getToken();
    setState(() => _token = token);
    debugPrint('📱 FCM token: $token');

    // Mensajes cuando la app está ABIERTA (foreground)
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      debugPrint('🔔 [FOREGROUND] Mensaje: ${message.messageId}');
      await _showForegroundNotification(message);
    });

    // Cuando el usuario toca una notificación y abre la app
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('🔔 [CLICK NOTIFICACIÓN] Datos: ${message.data}');
      // Aquí luego podemos navegar a la pantalla del ticket, etc.
    });
  }

  Future<void> _registerDeviceOnServer() async {
    final username = _usernameController.text.trim();

    if (username.isEmpty || _token == null) {
      setState(() {
        _registerMessage =
            'Escribe el nombre de usuario y espera a que aparezca el token.';
      });
      return;
    }

    setState(() {
      _isRegistering = true;
      _registerMessage = null;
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
          'fcm_token': _token,
        }),
      );

      if (!mounted) return;

      if (response.statusCode >= 200 && response.statusCode < 300) {
        setState(() {
          _registerMessage =
              '✅ Dispositivo registrado correctamente para el usuario "$username".';
        });
      } else {
        setState(() {
          _registerMessage =
              '❌ Error (${response.statusCode}): ${response.body}';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _registerMessage = '❌ Error de red: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isRegistering = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MJK Tickets',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0D6EFD)),
        useMaterial3: true,
      ),
      home: Scaffold(
        appBar: AppBar(
          title: const Text('MJK Tickets - Notificaciones'),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Token de este dispositivo:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              SelectableText(
                _token ?? 'Obteniendo token...',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 16),
              const Text(
                'Registrar este dispositivo en el servidor Django:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _usernameController,
                decoration: const InputDecoration(
                  labelText: 'Usuario (igual que en la web: erick, malvin, etc.)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isRegistering ? null : _registerDeviceOnServer,
                  icon: _isRegistering
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save),
                  label: Text(
                    _isRegistering
                        ? 'Registrando...'
                        : 'Registrar dispositivo en MJK Tickets',
                  ),
                ),
              ),
              if (_registerMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _registerMessage!,
                  style: const TextStyle(fontSize: 13),
                ),
              ],
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 16),
              const Text(
                'Cómo probar desde Firebase Cloud Messaging:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                '1. Copia el token de arriba.\n'
                '2. Ve a Firebase > Cloud Messaging > Enviar mensaje.\n'
                '3. Usa "Enviar mensaje de prueba" y pega el token.\n\n'
                '• Si la app está ABIERTA: verás una notificación dentro de la app.\n'
                '• Si la app está en segundo plano o el teléfono bloqueado:\n'
                '  verás la notificación normal en la barra / pantalla de bloqueo.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
