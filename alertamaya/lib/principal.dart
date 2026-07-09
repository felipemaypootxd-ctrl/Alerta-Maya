import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const AlertaMayaApp());

class AlertaMayaApp extends StatefulWidget {
  const AlertaMayaApp({super.key});

  @override
  State<AlertaMayaApp> createState() => _AlertaMayaAppState();
}

class _AlertaMayaAppState extends State<AlertaMayaApp> {
  bool _modoOscuro = false;

  @override
  void initState() {
    super.initState();
    _cargarPreferenciaTema();
  }

  Future<void> _cargarPreferenciaTema() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _modoOscuro = prefs.getBool('modoOscuro') ?? false;
    });
  }

  Future<void> _alternarTema() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _modoOscuro = !_modoOscuro;
    });
    await prefs.setBool('modoOscuro', _modoOscuro);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Alerta Maya',
      theme: _modoOscuro
          ? ThemeData.dark().copyWith(
              scaffoldBackgroundColor: const Color(0xFF121212),
              appBarTheme: const AppBarTheme(
                backgroundColor: Color(0xFF2C2C2C),
              ),
            )
          : ThemeData(
              primarySwatch: Colors.red,
              scaffoldBackgroundColor: const Color(0xFFF5F7FA),
              appBarTheme: const AppBarTheme(
                backgroundColor: Color(0xFFB71C1C),
              ),
            ),
      home: PantallaPrincipal(
        modoOscuro: _modoOscuro,
        onCambioTema: _alternarTema,
      ),
    );
  }
}

class PantallaPrincipal extends StatefulWidget {
  final bool modoOscuro;
  final VoidCallback onCambioTema;

  const PantallaPrincipal({
    super.key,
    required this.modoOscuro,
    required this.onCambioTema,
  });

  @override
  State<PantallaPrincipal> createState() => _PantallaPrincipalState();
}

class _PantallaPrincipalState extends State<PantallaPrincipal> {
  Database? _database;
  List<Map<String, dynamic>> _contactos = [];
  String _coordenadasTexto = "Buscando señal GPS...";
  Position? _ultimaPosicion;

  String _mensajePersonalizado = "Necesito auxilio inmediato.";
  bool _filtrarSoloAbiertos = false;

  final List<Map<String, dynamic>> _clinicasFijas = [
    // TICUL
    {
      "nombre": "Centro de Salud Ticul (Público)",
      "municipio": "Ticul",
      "lat": 20.394668,
      "lng": -89.538968,
      "apertura": 7,
      "cierre": 15,
    },
    {
      "nombre": "Clínica de Especialidades",
      "municipio": "Ticul",
      "lat": 20.398300,
      "lng": -89.533656,
      "apertura": 0,
      "cierre": 24,
    },
    {
      "nombre": "Hospital de la comunidad",
      "municipio": "Ticul",
      "lat": 20.399296,
      "lng": -89.537761,
      "apertura": 7,
      "cierre": 22,
    },
    {
      "nombre": "Consultari de Especialidades Médicas Ticul",
      "municipio": "Ticul",
      "lat": 20.398199,
      "lng": -89.539924,
      "apertura": 8,
      "cierre": 20,
    },
    {
      "nombre": "Consultorio COMUNITARIO ",
      "municipio": "Ticul",
      "lat": 20.398368,
      "lng": -89.556047,
      "apertura": 0,
      "cierre": 24,
    },

    // OXKUTZCAB
    {
      "nombre": "IMSS Bienestar Oxkutzcab (Público)",
      "municipio": "Oxkutzcab",
      "lat": 20.306638,
      "lng": -89.427790,
      "apertura": 8,
      "cierre": 20,
    },
    {
      "nombre": "San Miguel",
      "municipio": "Oxkutzcab",
      "lat": 20.305752,
      "lng": -89.426710,
      "apertura": 7,
      "cierre": 22,
    },
    {
      "nombre": "Laboratorios Chontalpa",
      "municipio": "Oxkutzcab",
      "lat": 20.303618,
      "lng": -89.420011,
      "apertura": 7,
      "cierre": 15,
    },
    {
      "nombre": "Oxmed ",
      "municipio": "Oxkutzcab",
      "lat": 20.299863,
      "lng": -89.418826,
      "apertura": 0,
      "cierre": 24,
    },
    {
      "nombre": "Medica Zafiro",
      "municipio": "Oxkutzcab",
      "lat": 20.300606,
      "lng": -89.417447,
      "apertura": 8,
      "cierre": 21,
    },

    // TEKAX
    {
      "nombre": "Centro integral de salud San Camilo de Lelis",
      "municipio": "Tekax",
      "lat": 20.202022,
      "lng": -89.287923,
      "apertura": 0,
      "cierre": 24,
    },
    {
      "nombre": "Centro de Salud Tekax",
      "municipio": "Tekax",
      "lat": 20.198936,
      "lng": -89.283311,
      "apertura": 0,
      "cierre": 24,
    },
    {
      "nombre": "UMF ISSTE",
      "municipio": "Tekax",
      "lat": 20.203022,
      "lng": -89.286498,
      "apertura": 7,
      "cierre": 23,
    },
    {
      "nombre": "Clinicura",
      "municipio": "Tekax",
      "lat": 20.213220,
      "lng": -89.281795,
      "apertura": 8,
      "cierre": 20,
    },
    {
      "nombre": "Clinikids",
      "municipio": "Tekax",
      "lat": 20.199625,
      "lng": -89.284192,
      "apertura": 8,
      "cierre": 16,
    },
  ];

  @override
  void initState() {
    super.initState();
    _inicializarServicios();
  }

  Future<void> _inicializarServicios() async {
    await _configurarSQLite();
    await _cargarPreferenciasLocales();
    await _obtenerUbicacionGPS();
  }

  Future<void> _cargarPreferenciasLocales() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _mensajePersonalizado =
          prefs.getString('mensajeSOS') ?? "Necesito auxilio inmediato.";
      _filtrarSoloAbiertos = prefs.getBool('filtrarAbiertos') ?? false;
    });
  }

  Future<void> _guardarFiltroClinicas(bool valor) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _filtrarSoloAbiertos = valor;
    });
    await prefs.setBool('filtrarAbiertos', valor);
  }

  Future<void> _guardarMensajeSOS(String nuevoMensaje) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _mensajePersonalizado = nuevoMensaje;
    });
    await prefs.setString('mensajeSOS', nuevoMensaje);
  }

  Future<void> _configurarSQLite() async {
    String rutaBD = p.join(await getDatabasesPath(), 'alertamaya.db');
    _database = await openDatabase(
      rutaBD,
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE contactos (id INTEGER PRIMARY KEY AUTOINCREMENT, nombre TEXT, telefono TEXT)',
        );
        await db.insert('contactos', {
          'nombre': 'Policía Municipal',
          'telefono': '9971234567',
        });
      },
    );
    _cargarContactos();
  }

  Future<void> _cargarContactos() async {
    if (_database == null) return;
    final List<Map<String, dynamic>> maps = await _database!.query('contactos');
    setState(() {
      _contactos = maps;
    });
  }

  Future<void> _agregarContacto(String nombre, String telefono) async {
    if (_database == null || nombre.isEmpty || telefono.isEmpty) return;
    await _database!.insert('contactos', {
      'nombre': nombre,
      'telefono': telefono,
    });
    _cargarContactos();
  }

  Future<void> _eliminarContacto(int id) async {
    if (_database == null) return;
    await _database!.delete('contactos', where: 'id = ?', whereArgs: [id]);
    _cargarContactos();
  }

  Future<void> _obtenerUbicacionGPS() async {
    try {
      LocationPermission permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
        if (permiso == LocationPermission.denied) return;
      }
      Position posicion = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      setState(() {
        _ultimaPosicion = posicion;
        _coordenadasTexto =
            "${posicion.latitude.toStringAsFixed(5)}, ${posicion.longitude.toStringAsFixed(5)}";
      });
    } catch (e) {
      setState(() {
        _coordenadasTexto = "Error de GPS Local o Permiso Denegado";
      });
    }
  }

  double _calcularDistanciaOffline(double latDestino, double lngDestino) {
    if (_ultimaPosicion == null) return -1.0;
    const double radioTierra = 6371.0;
    double lat1 = _ultimaPosicion!.latitude * math.pi / 180;
    double lng1 = _ultimaPosicion!.longitude * math.pi / 180;
    double lat2 = latDestino * math.pi / 180;
    double lng2 = lngDestino * math.pi / 180;
    double dLat = lat2 - lat1;
    double dLng = lng2 - lng1;
    double a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return radioTierra * c;
  }

  Map<String, dynamic> _obtenerEstadoHorario(int apertura, int cierre) {
    if (apertura == 0 && cierre == 24) {
      return {
        "texto": "Abierto (24 hrs)",
        "color": Colors.green,
        "abierto": true,
      };
    }
    int horaActual = DateTime.now().hour;
    if (horaActual >= apertura && horaActual < cierre) {
      return {
        "texto": "Abierto (Cierra a las $cierre:00 hrs)",
        "color": Colors.green,
        "abierto": true,
      };
    } else {
      return {
        "texto": "Cerrado (Abre a las $apertura:00 hrs)",
        "color": Colors.red,
        "abierto": false,
      };
    }
  }

  Future<void> _abrirMapaGoogle(double latDestino, double lngDestino) async {
    String urlMaps = _ultimaPosicion != null
        ? "https://www.google.com/maps/dir/?api=1&origin=${_ultimaPosicion!.latitude},${_ultimaPosicion!.longitude}&destination=$latDestino,$lngDestino&travelmode=driving"
        : "https://www.google.com/maps/search/?api=1&query=$latDestino,$lngDestino";

    final Uri url = Uri.parse(urlMaps);
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("No se pudo abrir la aplicación de mapas externa."),
        ),
      );
    }
  }

  Future<void> _dispararSOS() async {
    if (_contactos.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Agrega al menos un contacto primero.")),
      );
      return;
    }
    await _obtenerUbicacionGPS();
    String linkMapa = _ultimaPosicion != null
        ? "https://maps.google.com/?q=${_ultimaPosicion!.latitude},${_ultimaPosicion!.longitude}"
        : "Ubicación no disponible por satélite.";

    String mensajeAuxilio =
        "MAYA ALERTA: $_mensajePersonalizado Mi ubicación: $linkMapa";
    String todosLosDestinatarios = _contactos
        .map((c) => c['telefono'].toString().trim())
        .join(',');

    final Uri smsUri = Uri(
      scheme: 'sms',
      path: todosLosDestinatarios,
      queryParameters: <String, String>{'body': mensajeAuxilio},
    );

    if (await canLaunchUrl(smsUri)) {
      await launchUrl(smsUri);
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Error al abrir la aplicación de SMS.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    List<Map<String, dynamic>> clinicasProcesadas = _clinicasFijas.map((
      clinica,
    ) {
      double distancia = _calcularDistanciaOffline(
        clinica['lat'],
        clinica['lng'],
      );
      return {...clinica, 'distanciaCalculada': distancia};
    }).toList();

    if (_filtrarSoloAbiertos) {
      clinicasProcesadas = clinicasProcesadas.where((clinica) {
        final estado = _obtenerEstadoHorario(
          clinica['apertura'],
          clinica['cierre'],
        );
        return estado['abierto'] == true;
      }).toList();
    }

    Map<String, List<Map<String, dynamic>>> clinicasPorMunicipio = {
      "Ticul": [],
      "Oxkutzcab": [],
      "Tekax": [],
    };

    for (var clinica in clinicasProcesadas) {
      String m = clinica['municipio'];
      if (clinicasPorMunicipio.containsKey(m)) {
        clinicasPorMunicipio[m]!.add(clinica);
      }
    }

    clinicasPorMunicipio.forEach((municipio, lista) {
      lista.sort((a, b) {
        double distA = a['distanciaCalculada'] as double;
        double distB = b['distanciaCalculada'] as double;
        if (distA == -1.0) return 1;
        if (distB == -1.0) return -1;
        return distA.compareTo(distB);
      });
    });

    List<String> municipiosOrdenados = clinicasPorMunicipio.keys.toList();
    municipiosOrdenados.sort((a, b) {
      List<Map<String, dynamic>> listaA = clinicasPorMunicipio[a]!;
      List<Map<String, dynamic>> listaB = clinicasPorMunicipio[b]!;

      if (listaA.isEmpty) return 1;
      if (listaB.isEmpty) return -1;

      double masCercanoA = listaA.first['distanciaCalculada'] as double;
      double masCercanoB = listaB.first['distanciaCalculada'] as double;

      if (masCercanoA == -1.0) return 1;
      if (masCercanoB == -1.0) return -1;
      return masCercanoA.compareTo(masCercanoB);
    });

    String? nombreClinicaMasCercanaGlobal;
    double menorDistanciaGlobal = double.infinity;
    for (var lista in clinicasPorMunicipio.values) {
      if (lista.isNotEmpty) {
        double dist = lista.first['distanciaCalculada'] as double;
        if (dist >= 0 && dist < menorDistanciaGlobal) {
          menorDistanciaGlobal = dist;
          nombreClinicaMasCercanaGlobal = lista.first['nombre'];
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ALERTA MAYA',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _obtenerUbicacionGPS,
          ),
          IconButton(
            icon: Icon(
              widget.modoOscuro ? Icons.light_mode : Icons.dark_mode,
              color: Colors.white,
            ),
            onPressed: widget.onCambioTema,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: GestureDetector(
                onTap: _dispararSOS,
                child: Container(
                  width: 155,
                  height: 155,
                  decoration: const BoxDecoration(
                    color: Color(0xFFD32F2F),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 10,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text(
                      "SOS",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 25),

            Card(
              elevation: 2,
              child: ListTile(
                leading: const Icon(Icons.gps_fixed, color: Colors.blue),
                title: const Text(
                  "Ubicación actual",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(_coordenadasTexto),
              ),
            ),
            const SizedBox(height: 20),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Contactos de emergencia",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.add_circle,
                    color: Colors.green,
                    size: 28,
                  ),
                  onPressed: () => _mostrarDialogoAgregarContacto(),
                ),
              ],
            ),
            const Divider(),

            _contactos.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8.0),
                    child: Text(
                      "No hay contactos registrados",
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _contactos.length,
                    itemBuilder: (context, index) {
                      final c = _contactos[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: ListTile(
                          leading: const Icon(
                            Icons.person,
                            color: Colors.amber,
                          ),
                          title: Text(c['nombre']),
                          subtitle: Text(c['telefono']),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _eliminarContacto(c['id']),
                          ),
                        ),
                      );
                    },
                  ),

            Card(
              margin: const EdgeInsets.only(top: 12),
              elevation: 1,
              color: widget.modoOscuro ? Colors.grey[900] : Colors.white,
              child: ListTile(
                leading: const Icon(
                  Icons.mark_chat_unread_rounded,
                  color: Colors.green,
                ),
                title: const Text(
                  "Mensaje de emergencia:",
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  '"$_mensajePersonalizado"',
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
                trailing: const Icon(Icons.edit, size: 18),
                onTap: _mostrarDialogoEditarMensaje,
              ),
            ),
            const SizedBox(height: 25),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    "Infraestructura de Salud Local",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _filtrarSoloAbiertos ? "Solo Abiertos" : "Todos",
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    Transform.scale(
                      scale: 0.85,
                      child: Switch(
                        value: _filtrarSoloAbiertos,
                        activeColor: Colors.green,
                        onChanged: (valor) {
                          _guardarFiltroClinicas(valor);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const Divider(),

            clinicasProcesadas.isEmpty
                ? Card(
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    color: widget.modoOscuro
                        ? const Color(0xFF2C1E11)
                        : const Color(0xFFFFF3E0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: const BorderSide(
                        color: Colors.orangeAccent,
                        width: 1,
                      ),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(20.0),
                      child: Column(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: Colors.orange,
                            size: 48,
                          ),
                          SizedBox(height: 10),
                          Text(
                            "¡sin datos",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.orange,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            "No hay ninguna clínica abierta en este momento bajo el filtro seleccionado. Desactiva 'Solo Abiertos' para consultar los centros médicos de urgencia.",
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, height: 1.3),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: municipiosOrdenados.length,
                    itemBuilder: (context, sectionIndex) {
                      String municipio = municipiosOrdenados[sectionIndex];
                      List<Map<String, dynamic>> clinicasDelMunicipio =
                          clinicasPorMunicipio[municipio]!;

                      if (clinicasDelMunicipio.isEmpty)
                        return const SizedBox.shrink();

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(
                              top: 16.0,
                              bottom: 8.0,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.location_city,
                                  size: 20,
                                  color: Colors.blueGrey,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  municipio.toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.2,
                                    color: Colors.blueGrey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: clinicasDelMunicipio.length,
                            itemBuilder: (context, index) {
                              final clinica = clinicasDelMunicipio[index];
                              double distancia =
                                  clinica['distanciaCalculada'] as double;

                              String textoDistancia = distancia >= 0
                                  ? "${distancia.toStringAsFixed(2)} km de distancia"
                                  : "Calculando distancia...";

                              Map<String, dynamic> estadoHorario =
                                  _obtenerEstadoHorario(
                                    clinica['apertura'],
                                    clinica['cierre'],
                                  );
                              bool esLaMasCercanaGlobal =
                                  clinica['nombre'] ==
                                  nombreClinicaMasCercanaGlobal;

                              return Card(
                                margin: const EdgeInsets.symmetric(vertical: 6),
                                elevation: esLaMasCercanaGlobal ? 4 : 2,
                                shape: esLaMasCercanaGlobal
                                    ? RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        side: const BorderSide(
                                          color: Colors.redAccent,
                                          width: 1.5,
                                        ),
                                      )
                                    : null,
                                child: ListTile(
                                  onTap: () => _abrirMapaGoogle(
                                    clinica['lat'],
                                    clinica['lng'],
                                  ),
                                  leading: Icon(
                                    Icons.local_hospital,
                                    color: esLaMasCercanaGlobal
                                        ? Colors.redAccent
                                        : Colors.red,
                                    size: 36,
                                  ),
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          clinica['nombre'],
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      if (esLaMasCercanaGlobal)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.redAccent,
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: const Text(
                                            "EL MÁS CERCANO",
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 8,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4.0),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          estadoHorario['texto'],
                                          style: TextStyle(
                                            color: estadoHorario['color'],
                                            fontWeight: FontWeight.w600,
                                            fontSize: 11,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.navigation_rounded,
                                              size: 14,
                                              color: Colors.blueGrey,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              textoDistancia,
                                              style: const TextStyle(
                                                color: Colors.blueGrey,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  trailing: const Icon(
                                    Icons.assistant_direction,
                                    color: Colors.redAccent,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
          ],
        ),
      ),
    );
  }

  void _mostrarDialogoEditarMensaje() {
    final mensajeController = TextEditingController(
      text: _mensajePersonalizado,
    );
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Editar Plantilla de Auxilio"),
        content: TextField(
          controller: mensajeController,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: "Escribe tu condición médica...",
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancelar"),
          ),
          TextButton(
            onPressed: () {
              _guardarMensajeSOS(mensajeController.text);
              Navigator.pop(context);
            },
            child: const Text("Guardar"),
          ),
        ],
      ),
    );
  }

  void _mostrarDialogoAgregarContacto() {
    final nombreController = TextEditingController();
    final telefonoController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Nuevo Contacto"),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nombreController,
                decoration: const InputDecoration(labelText: 'Nombre'),
                validator: (val) => val == null || val.trim().isEmpty
                    ? 'Ingresa un nombre válido'
                    : null,
              ),
              TextFormField(
                controller: telefonoController,
                decoration: const InputDecoration(
                  labelText: 'Teléfono',
                  hintText: 'Ej. 9971234567',
                  counterText: "",
                ),
                keyboardType: TextInputType.phone,
                maxLength: 10,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (val) {
                  if (val == null || val.isEmpty) {
                    return 'El teléfono es obligatorio';
                  }
                  if (val.length != 10) {
                    return 'Debe tener exactamente 10 dígitos';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancelar"),
          ),
          TextButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                _agregarContacto(
                  nombreController.text.trim(),
                  telefonoController.text.trim(),
                );
                Navigator.pop(context);
              }
            },
            child: const Text("Guardar"),
          ),
        ],
      ),
    );
  }
}
