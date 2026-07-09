import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'principal.dart';

class InicioSesion extends StatefulWidget {
  const InicioSesion({super.key});

  @override
  State<InicioSesion> createState() => _InicioSesionState();
}

class _InicioSesionState extends State<InicioSesion> {
  final TextEditingController gmailController = TextEditingController();
  final TextEditingController contrasenaController = TextEditingController();
  final TextEditingController confirmarContrasenaController =
      TextEditingController();

  String vistaActual = 'login';
  bool ocultarContrasena = true;
  bool ocultarConfirmar = true;
  Database? _database;

  @override
  void initState() {
    super.initState();
    _initDatabase();
    _cargarCredenciales();
  }

  Future<void> _initDatabase() async {
    String rutaBD = p.join(await getDatabasesPath(), 'alertamaya.db');
    _database = await openDatabase(
      rutaBD,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE usuarios (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            gmail TEXT UNIQUE,
            contrasena TEXT
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS usuarios (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            gmail TEXT UNIQUE,
            contrasena TEXT
          )
        ''');
      },
    );
  }

  Future<void> _cargarCredenciales() async {
    final prefs = await SharedPreferences.getInstance();
    gmailController.text = prefs.getString('gmail') ?? '';
    contrasenaController.text = prefs.getString('contrasena') ?? '';
  }

  Future<void> _guardarCredenciales(String email, String pass) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gmail', email);
    await prefs.setString('contrasena', pass);
  }

  Future<void> _registrarCuenta() async {
    if (_database == null) return;

    String email = gmailController.text.trim();
    String pass = contrasenaController.text.trim();
    String confirmPass = confirmarContrasenaController.text.trim();

    if (email.isEmpty || pass.isEmpty || confirmPass.isEmpty) {
      _mostrarMensaje("❌ Ingrese todos los campos");
      return;
    }

    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(email)) {
      _mostrarMensaje("❌ Correo electrónico inválido");
      return;
    }

    if (pass != confirmPass) {
      _mostrarMensaje("❌ Las contraseñas no coinciden");
      return;
    }

    try {
      await _database!.insert('usuarios', {'gmail': email, 'contrasena': pass});
      _mostrarMensaje("✅ Cuenta registrada");
      _limpiarCampos();
      setState(() => vistaActual = 'login');
    } catch (e) {
      _mostrarMensaje("⚠️ Correo ya registrado");
    }
  }

  Future<void> _autenticar() async {
    if (_database == null) return;

    String email = gmailController.text.trim();
    String pass = contrasenaController.text.trim();

    if (email.isEmpty || pass.isEmpty) {
      _mostrarMensaje("Por favor ingresa correo y contraseña");
      return;
    }

    final List<Map<String, dynamic>> resultado = await _database!.query(
      'usuarios',
      where: 'gmail = ? AND contrasena = ?',
      whereArgs: [email, pass],
    );

    if (resultado.isEmpty) {
      _mostrarMensaje("❌ La cuenta no existe o los datos son incorrectos");
      return;
    }

    await _guardarCredenciales(email, pass);

    if (!mounted) return;
    _limpiarCampos();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const AlertaMayaApp()),
    );
  }

  void _mostrarMensaje(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: Colors.black87,
      ),
    );
  }

  void _limpiarCampos() {
    gmailController.clear();
    contrasenaController.clear();
    confirmarContrasenaController.clear();
  }

  @override
  void dispose() {
    gmailController.dispose();
    contrasenaController.dispose();
    confirmarContrasenaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Card(
            elevation: 8,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'logo.png',
                    width: 100,
                    height: 100,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return const FlutterLogo(size: 100);
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    vistaActual == 'login'
                        ? 'Bienvenido de nuevo'
                        : 'Crea tu cuenta',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Campo correo
                  TextField(
                    controller: gmailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Correo electrónico',
                      prefixIcon: const Icon(Icons.email_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Campo contraseña
                  TextField(
                    controller: contrasenaController,
                    obscureText: ocultarContrasena,
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          ocultarContrasena
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () => setState(
                          () => ocultarContrasena = !ocultarContrasena,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (vistaActual == 'registro') ...[
                    TextField(
                      controller: confirmarContrasenaController,
                      obscureText: ocultarConfirmar,
                      decoration: InputDecoration(
                        labelText: 'Confirmar contraseña',
                        prefixIcon: const Icon(Icons.lock_clock_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            ocultarConfirmar
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () => setState(
                            () => ocultarConfirmar = !ocultarConfirmar,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  ElevatedButton(
                    onPressed: vistaActual == 'login'
                        ? _autenticar
                        : _registrarCuenta,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40,
                        vertical: 14,
                      ),
                    ),
                    child: Text(
                      vistaActual == 'login'
                          ? 'Iniciar sesión'
                          : 'Registrar',
                      style: const TextStyle(fontSize: 16, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 12),

                  TextButton(
                    onPressed: () {
                      _limpiarCampos();
                      setState(() {
                        vistaActual =
                            vistaActual == 'login' ? 'registro' : 'login';
                      });
                    },
                    child: Text(
                      vistaActual == 'login'
                          ? '¿No tienes cuenta? Regístrate aquí'
                          : '¿Ya tienes cuenta? Inicia sesión',
                      style: const TextStyle(color: Colors.blue),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
