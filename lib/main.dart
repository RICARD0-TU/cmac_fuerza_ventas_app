import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models/scoring.dart';
import 'services/sales_repository.dart';

const supabaseUrl = 'https://xlxnnijvjidiozzmqddx.supabase.co';
const supabaseKey = 'sb_publishable_Fu3i08lzdrgQCILg-BIYfg_0Z2JcYTj';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseKey);
  runApp(const SalesForceApp());
}

class SalesForceApp extends StatelessWidget {
  const SalesForceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'CMAC Fuerza de Ventas',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5F7FA),
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.red,
          primary: AppColors.red,
          secondary: AppColors.blue,
          tertiary: AppColors.gold,
        ),
        appBarTheme: const AppBarTheme(
          elevation: 0,
          centerTitle: false,
          backgroundColor: AppColors.red,
          foregroundColor: Colors.white,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFFE1E5EA)),
          ),
        ),
      ),
      home: Supabase.instance.client.auth.currentSession == null
          ? const LoginPage()
          : const SalesHomePage(),
    );
  }
}

class AppColors {
  static const red = Color(0xFFC61920);
  static const darkRed = Color(0xFF8F1015);
  static const gold = Color(0xFFFFC400);
  static const blue = Color(0xFF0057A8);
  static const green = Color(0xFF149447);
  static const ink = Color(0xFF17202A);
  static const muted = Color(0xFF667085);
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final userController = TextEditingController();
  final passwordController = TextEditingController();
  bool loading = false;
  bool hidePassword = true;
  String? error;

  @override
  void dispose() {
    userController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> login() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final input = userController.text.trim();
      final email = input.contains('@') ? input : '$input@cmacdelsanta.test';

      await Supabase.instance.client.auth.signInWithPassword(
        email: email,
        password: passwordController.text.trim(),
      );

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const SalesHomePage()),
      );
    } on AuthException catch (e) {
      setState(() => error = e.message);
    } catch (_) {
      setState(() => error = 'No se pudo iniciar sesion. Revisa tu conexion.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 28),
            const BrandHeader(),
            const SizedBox(height: 28),
            Text(
              'Fuerza de ventas',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Gestiona cartera, visitas, preaprobados y solicitudes desde campo.',
              style: TextStyle(color: AppColors.muted, height: 1.4),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: userController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Codigo de empleado o correo',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: passwordController,
              obscureText: hidePassword,
              decoration: InputDecoration(
                labelText: 'Contrasena',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => hidePassword = !hidePassword),
                  icon: Icon(hidePassword ? Icons.visibility : Icons.visibility_off),
                ),
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(error!, style: const TextStyle(color: AppColors.red)),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: loading ? null : login,
              icon: loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.login),
              label: const Text('Ingresar'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.red,
                minimumSize: const Size.fromHeight(52),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SalesHomePage extends StatefulWidget {
  const SalesHomePage({super.key});

  @override
  State<SalesHomePage> createState() => _SalesHomePageState();
}

class _SalesHomePageState extends State<SalesHomePage> {
  final db = Supabase.instance.client;
  late final repo = SalesRepository(db);
  int selectedIndex = 0;
  bool loading = true;
  String? error;

  Map<String, dynamic> asesor = {};
  List<Map<String, dynamic>> cartera = [];
  List<Map<String, dynamic>> solicitudes = [];
  List<Map<String, dynamic>> productos = [];
  List<Map<String, dynamic>> notificaciones = [];
  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    setState(() {
      loading = true;
      error = null;
    });

    if (db.auth.currentUser == null) {
      setState(() {
        error = 'No hay una sesion activa. Inicia sesion nuevamente.';
        loading = false;
      });
      return;
    }

    try {
      final asesorRow = await db
          .from('asesores')
          .select()
          .eq('user_id', db.auth.currentUser!.id)
          .maybeSingle();

      if (asesorRow == null) {
        throw Exception('Tu usuario aun no esta vinculado a un asesor.');
      }

      final asesorId = asesorRow['id'];
      final carteraData = toMaps(await db
          .from('vw_cartera_asesor_dia')
          .select()
          .eq('asesor_id', asesorId)
          .order('score_prioridad', ascending: false));
      final clienteIds = carteraData
          .map((item) => '${item['cliente_id'] ?? ''}')
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();
      final solicitudFilter = clienteIds.isEmpty
          ? 'asesor_id.eq.$asesorId'
          : 'asesor_id.eq.$asesorId,cliente_id.in.(${clienteIds.join(',')})';

      final results = await Future.wait([
        db
            .from('solicitudes_credito')
            .select('*, clientes(nombres, apellidos, numero_documento)')
            .or(solicitudFilter)
            .order('created_at', ascending: false)
            .limit(50),
        db.from('productos_financieros').select().eq('categoria', 'credito').eq('activo', true).order('nombre'),
        db
            .from('notificaciones')
            .select()
            .eq('asesor_id', asesorId)
            .order('created_at', ascending: false)
            .limit(10),
      ]);

      setState(() {
        asesor = Map<String, dynamic>.from(asesorRow);
        cartera = carteraData;
        solicitudes = toMaps(results[0]);
        productos = toMaps(results[1]);
        notificaciones = toMaps(results[2]);
        loading = false;
      });
    } catch (e) {
      setState(() {
        error = '$e';
        loading = false;
      });
    }
  }

  List<Map<String, dynamic>> toMaps(Object? value) {
    if (value == null) return [];
    return List<Map<String, dynamic>>.from(
      (value as List).map((item) => Map<String, dynamic>.from(item)),
    );
  }

  Future<void> updateVisit(Map<String, dynamic> item, String state, String note) async {
    await db.from('cartera_diaria').update({
      'estado_visita': state,
      'resultado_visita': state,
      'observacion_visita': note,
      'timestamp_visita': DateTime.now().toIso8601String(),
    }).eq('id', item['id']);
    await loadData();
  }

  Future<void> createApplication(Map<String, dynamic> item, Map<String, dynamic> data) async {
    await db.from('solicitudes_credito').insert({
      'cliente_id': item['cliente_id'],
      'asesor_id': asesor['id'],
      'agencia_id': item['agencia_id'],
      'canal': 'asesor',
      'producto_id': data['producto_id'],
      'tipo_negocio': item['tipo_negocio'],
      'nombre_negocio': item['nombre_negocio'],
      'monto_solicitado': data['monto'],
      'plazo_meses': data['plazo'],
      'destino_credito': data['destino'],
      'tea_referencial': data['tea'],
      'cuota_estimada': data['cuota'],
      'estado': 'enviado',
    });
    await updateVisit(item, 'negocio_cerrado', 'Solicitud enviada desde campo');
  }

  Future<void> saveFieldSheet(Map<String, dynamic> item, Map<String, dynamic> data) async {
    try {
      await repo.saveFieldSheetAndSendToCommittee(
        asesor: asesor,
        cliente: item,
        data: data,
      );
      await loadData();
      showMessage(data['descalificado'] == true ? 'Ficha registrada como rechazada.' : 'Ficha enviada al comite.');
    } catch (e) {
      showMessage('No se pudo enviar la ficha: $e');
    }
  }

  Future<Map<String, dynamic>?> consultBuro(Map<String, dynamic> item) async {
    try {
      final result = await repo.consultBuro(asesor: asesor, cliente: item);
      return result;
    } catch (e) {
      showMessage('No se pudo consultar buro: $e');
      return null;
    }
  }

  Future<void> createProspect(Map<String, dynamic> data) async {
    try {
      final cliente = await db.from('clientes').insert({
        'tipo_documento': 'DNI',
        'numero_documento': data['numero_documento'],
        'nombres': data['nombres'],
        'apellidos': data['apellidos'],
        'telefono': data['telefono'],
        'distrito': data['distrito'],
        'tipo_negocio': data['tipo_negocio'],
        'nombre_negocio': data['nombre_negocio'],
        'direccion_negocio': data['direccion_negocio'],
        'es_prospecto': true,
      }).select().single();

      await db.from('cartera_diaria').insert({
        'asesor_id': asesor['id'],
        'cliente_id': cliente['id'],
        'agencia_id': asesor['agencia_id'],
        'tipo_gestion': 'NUEVA_SOLICITUD',
        'prioridad': 'normal',
        'score_prioridad': 60,
        'monto_credito': data['monto_credito'],
        'estado_visita': 'pendiente',
      });
      await loadData();
    } catch (e) {
      showMessage('No se pudo crear el prospecto: $e');
    }
  }

  Future<void> addDocument(Map<String, dynamic> item, String type) async {
    try {
      final solicitud = await db
          .from('solicitudes_credito')
          .select('id')
          .eq('cliente_id', item['cliente_id'])
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (solicitud == null) {
        showMessage('Primero crea una solicitud para registrar documentos.');
        return;
      }

      await db.from('solicitudes_documentos').insert({
        'solicitud_id': solicitud['id'],
        'cliente_id': item['cliente_id'],
        'asesor_id': asesor['id'],
        'tipo_documento': type,
        'storage_path': 'pendiente_carga/${solicitud['id']}/$type',
      });
      showMessage('Documento registrado en Supabase.');
    } catch (e) {
      showMessage('No se pudo registrar el documento: $e');
    }
  }

  void showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> logout() async {
    await db.auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LoginPage()));
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardTab(
        asesor: asesor,
        cartera: cartera,
        solicitudes: solicitudes,
        notificaciones: notificaciones,
        onRefresh: loadData,
      ),
      PortfolioTab(
        cartera: cartera,
        productos: productos,
        onRefresh: loadData,
        onVisit: updateVisit,
        onCreateApplication: createApplication,
        onSaveFieldSheet: saveFieldSheet,
        onCreateProspect: createProspect,
        onAddDocument: addDocument,
        onConsultBuro: consultBuro,
      ),
      AgendaTab(cartera: cartera, onVisit: updateVisit),
      ApplicationsTab(solicitudes: solicitudes),
      ProfileTab(asesor: asesor, onLogout: logout),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const BrandHeader(compact: true),
        actions: [
          IconButton(onPressed: loadData, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? ErrorView(error: error!, onRetry: loadData)
              : pages[selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) => setState(() => selectedIndex = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Inicio'),
          NavigationDestination(icon: Icon(Icons.route_outlined), selectedIcon: Icon(Icons.route), label: 'Cartera'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Agenda'),
          NavigationDestination(icon: Icon(Icons.assignment_outlined), selectedIcon: Icon(Icons.assignment), label: 'Solicitudes'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Perfil'),
        ],
      ),
    );
  }
}

class DashboardTab extends StatelessWidget {
  const DashboardTab({
    super.key,
    required this.asesor,
    required this.cartera,
    required this.solicitudes,
    required this.notificaciones,
    required this.onRefresh,
  });

  final Map<String, dynamic> asesor;
  final List<Map<String, dynamic>> cartera;
  final List<Map<String, dynamic>> solicitudes;
  final List<Map<String, dynamic>> notificaciones;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final pendientes = cartera.where((item) => item['estado_visita'] == 'pendiente').length;
    final cerrados = cartera.where((item) => item['estado_visita'] == 'negocio_cerrado').length;
    final monto = cartera.fold<num>(0, (sum, item) => sum + number(item['monto_credito']));
    final enviados = solicitudes.where((item) => '${item['estado']}' != 'borrador').length;
    final avance = cartera.isEmpty ? 0 : ((cerrados + enviados) / (cartera.length + enviados) * 100).round();

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          HeroPanel(
            title: 'Hola, ${asesor['nombres'] ?? 'asesor'}',
            subtitle: '${asesor['zona'] ?? 'Zona asignada'} | Codigo ${asesor['codigo_empleado'] ?? '-'}',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: MetricCard(label: 'Visitas', value: '${cartera.length}', icon: Icons.groups_outlined)),
              const SizedBox(width: 10),
              Expanded(child: MetricCard(label: 'Pendientes', value: '$pendientes', icon: Icons.schedule)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: MetricCard(label: 'Cerradas', value: '$cerrados', icon: Icons.check_circle_outline)),
              const SizedBox(width: 10),
              Expanded(child: MetricCard(label: 'Monto', value: money(monto), icon: Icons.payments_outlined)),
            ],
          ),
          const SizedBox(height: 18),
          const SectionTitle('Meta mensual'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: MetricCard(label: 'Avance', value: '$avance%', icon: Icons.flag_outlined)),
                      const SizedBox(width: 10),
                      Expanded(child: MetricCard(label: 'Solicitudes', value: '$enviados', icon: Icons.assignment_turned_in_outlined)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: (avance / 100).clamp(0, 1).toDouble(),
                    color: AppColors.green,
                    backgroundColor: const Color(0xFFE1E5EA),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle('Embudo de ventas'),
          FunnelView(cartera: cartera, solicitudes: solicitudes),
          const SizedBox(height: 18),
          const SectionTitle('Prioridad de hoy'),
          if (cartera.isEmpty)
            const EmptyState(text: 'No tienes cartera asignada para hoy.')
          else
            ...cartera.take(3).map((item) => CustomerCard(item: item)),
          const SizedBox(height: 18),
          const SectionTitle('Alertas'),
          if (notificaciones.isEmpty)
            const EmptyState(text: 'Sin alertas por ahora.')
          else
            ...notificaciones.map(
              (item) => SimpleCard(
                icon: Icons.notifications_none,
                title: '${item['titulo'] ?? 'Notificacion'}',
                subtitle: '${item['cuerpo'] ?? ''}',
              ),
            ),
          const SizedBox(height: 18),
          const SectionTitle('Solicitudes recientes'),
          if (solicitudes.isEmpty)
            const EmptyState(text: 'Todavia no registras solicitudes.')
          else
            ...solicitudes.take(3).map((item) => ApplicationCard(item: item)),
        ],
      ),
    );
  }
}

class PortfolioTab extends StatelessWidget {
  const PortfolioTab({
    super.key,
    required this.cartera,
    required this.productos,
    required this.onRefresh,
    required this.onVisit,
    required this.onCreateApplication,
    required this.onSaveFieldSheet,
    required this.onCreateProspect,
    required this.onAddDocument,
    required this.onConsultBuro,
  });

  final List<Map<String, dynamic>> cartera;
  final List<Map<String, dynamic>> productos;
  final Future<void> Function() onRefresh;
  final Future<void> Function(Map<String, dynamic>, String, String) onVisit;
  final Future<void> Function(Map<String, dynamic>, Map<String, dynamic>) onCreateApplication;
  final Future<void> Function(Map<String, dynamic>, Map<String, dynamic>) onSaveFieldSheet;
  final Future<void> Function(Map<String, dynamic>) onCreateProspect;
  final Future<void> Function(Map<String, dynamic>, String) onAddDocument;
  final Future<Map<String, dynamic>?> Function(Map<String, dynamic>) onConsultBuro;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              const Expanded(child: SectionTitle('Cartera asignada')),
              IconButton.filled(
                onPressed: () async {
                  final data = await Navigator.of(context).push<Map<String, dynamic>>(
                    MaterialPageRoute(builder: (_) => const ProspectFormPage()),
                  );
                  if (data != null) await onCreateProspect(data);
                },
                icon: const Icon(Icons.person_add_alt_1),
                tooltip: 'Nuevo prospecto',
              ),
            ],
          ),
          if (cartera.isEmpty)
            const EmptyState(text: 'No hay clientes para gestionar.')
          else
            ...cartera.map(
              (item) => CustomerCard(
                item: item,
                actions: [
                  OutlinedButton.icon(
                    onPressed: () => openVisitDialog(context, item, onVisit),
                    icon: const Icon(Icons.edit_location_alt_outlined),
                    label: const Text('Visita'),
                  ),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CustomerDetailPage(
                          item: item,
                          productos: productos,
                          onCreateApplication: onCreateApplication,
                          onSaveFieldSheet: onSaveFieldSheet,
                          onVisit: onVisit,
                          onAddDocument: onAddDocument,
                          onConsultBuro: onConsultBuro,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.chevron_right),
                    label: const Text('Gestionar'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class ApplicationsTab extends StatelessWidget {
  const ApplicationsTab({super.key, required this.solicitudes});

  final List<Map<String, dynamic>> solicitudes;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SectionTitle('Solicitudes de credito'),
        if (solicitudes.isEmpty)
          const EmptyState(text: 'Las solicitudes creadas desde campo apareceran aqui.')
        else
          ...solicitudes.map((item) => ApplicationCard(item: item, showDetail: true)),
      ],
    );
  }
}

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key, required this.asesor, required this.onLogout});

  final Map<String, dynamic> asesor;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const BrandHeader(),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${asesor['nombres'] ?? ''} ${asesor['apellidos'] ?? ''}',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 12),
                InfoRow(label: 'Codigo', value: '${asesor['codigo_empleado'] ?? '-'}'),
                InfoRow(label: 'Perfil', value: '${asesor['perfil'] ?? '-'}'),
                InfoRow(label: 'Zona', value: '${asesor['zona'] ?? '-'}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: onLogout,
          icon: const Icon(Icons.logout),
          label: const Text('Cerrar sesion'),
          style: FilledButton.styleFrom(backgroundColor: AppColors.red),
        ),
      ],
    );
  }
}

class CustomerDetailPage extends StatefulWidget {
  const CustomerDetailPage({
    super.key,
    required this.item,
    required this.productos,
    required this.onCreateApplication,
    required this.onSaveFieldSheet,
    required this.onVisit,
    required this.onAddDocument,
    required this.onConsultBuro,
  });

  final Map<String, dynamic> item;
  final List<Map<String, dynamic>> productos;
  final Future<void> Function(Map<String, dynamic>, Map<String, dynamic>) onCreateApplication;
  final Future<void> Function(Map<String, dynamic>, Map<String, dynamic>) onSaveFieldSheet;
  final Future<void> Function(Map<String, dynamic>, String, String) onVisit;
  final Future<void> Function(Map<String, dynamic>, String) onAddDocument;
  final Future<Map<String, dynamic>?> Function(Map<String, dynamic>) onConsultBuro;

  @override
  State<CustomerDetailPage> createState() => _CustomerDetailPageState();
}

class _CustomerDetailPageState extends State<CustomerDetailPage> {
  bool saving = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Scaffold(
      appBar: AppBar(title: const Text('Gestion comercial')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          CustomerCard(item: item),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => showContactDialog(context, item),
                  icon: const Icon(Icons.call_outlined),
                  label: const Text('Contactar'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => showMapDialog(context, item),
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Ubicacion'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: consultBuro,
            icon: const Icon(Icons.shield_outlined),
            label: const Text('Consultar buro y lista negra'),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionTitle('Ficha del cliente'),
                  InfoRow(label: 'Documento', value: '${item['numero_documento'] ?? '-'}'),
                  InfoRow(label: 'Telefono', value: '${item['telefono'] ?? '-'}'),
                  InfoRow(label: 'Distrito', value: '${item['distrito'] ?? '-'}'),
                  InfoRow(label: 'Negocio', value: '${item['nombre_negocio'] ?? item['tipo_negocio'] ?? '-'}'),
                  InfoRow(label: 'Direccion negocio', value: '${item['direccion_negocio'] ?? '-'}'),
                  InfoRow(label: 'Calificacion SBS', value: '${item['calificacion_sbs'] ?? '-'}'),
                  InfoRow(label: 'Segmento', value: '${item['segmento'] ?? '-'}'),
                  InfoRow(label: 'Score transaccional', value: '${item['score_transaccional'] ?? '-'}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionTitle('Embudo y agenda'),
                  InfoRow(label: 'Etapa', value: '${item['etapa_venta'] ?? stageFromVisit(item['estado_visita'])}'),
                  InfoRow(label: 'Proxima visita', value: dateText(item['proxima_visita'])),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => openVisitDialog(context, item, widget.onVisit),
                    icon: const Icon(Icons.edit_calendar_outlined),
                    label: const Text('Actualizar visita'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionTitle('Evaluacion rapida'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      StatusChip(label: 'Prioridad ${item['prioridad'] ?? '-'}', color: priorityColor(item['prioridad'])),
                      StatusChip(label: '${item['tipo_gestion'] ?? 'Gestion'}', color: AppColors.blue),
                      StatusChip(label: money(item['monto_credito'] ?? item['monto_hipotesis']), color: AppColors.green),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Registra la ficha de campo y luego crea la solicitud si el cliente acepta.',
                    style: TextStyle(color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: saving ? null : saveSheet,
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Evaluacion de campo'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: saving ? null : openSimulator,
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Simular credito'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => openDocuments(context),
            icon: const Icon(Icons.folder_copy_outlined),
            label: Text('Documentos (${number(item['documentos_count']).round()})'),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: saving ? null : openApplicationForm,
            icon: const Icon(Icons.note_add_outlined),
            label: const Text('Crear solicitud'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
          ),
        ],
      ),
    );
  }

  Future<void> saveSheet() async {
    final data = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => FieldSheetFormPage(cliente: widget.item)),
    );
    if (data == null) return;
    setState(() => saving = true);
    await widget.onSaveFieldSheet(widget.item, data);
    if (mounted) setState(() => saving = false);
  }

  Future<void> openSimulator() async {
    final data = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => ApplicationFormPage(cliente: widget.item, productos: widget.productos, onlySimulate: true)),
    );
    if (data != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Simulacion lista: cuota ${money(data['cuota'])}')),
      );
    }
  }

  Future<void> consultBuro() async {
    final result = await widget.onConsultBuro(widget.item);
    if (!mounted || result == null) return;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Resultado de buro'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InfoRow(label: 'SBS', value: '${result['calificacion_sbs'] ?? '-'}'),
            InfoRow(label: 'Lista negra', value: result['en_lista_negra'] == true ? 'Si' : 'No'),
            InfoRow(label: 'Deuda total', value: money(result['deuda_total_pen'])),
            if (result['motivo_bloqueo'] != null)
              InfoRow(label: 'Motivo', value: '${result['motivo_bloqueo']}'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cerrar')),
        ],
      ),
    );
  }

  void openDocuments(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DocumentsPage(
          cliente: widget.item,
          onAddDocument: (type) => widget.onAddDocument(widget.item, type),
        ),
      ),
    );
  }

  Future<void> openApplicationForm() async {
    final data = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => ApplicationFormPage(
          cliente: widget.item,
          productos: widget.productos,
        ),
      ),
    );
    if (data == null) return;
    setState(() => saving = true);
    try {
      await widget.onCreateApplication(widget.item, data);
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Solicitud registrada.')));
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo registrar la solicitud: $e')));
    }
  }
}

class AgendaTab extends StatelessWidget {
  const AgendaTab({super.key, required this.cartera, required this.onVisit});

  final List<Map<String, dynamic>> cartera;
  final Future<void> Function(Map<String, dynamic>, String, String) onVisit;

  @override
  Widget build(BuildContext context) {
    final agenda = [...cartera]
      ..sort((a, b) => '${a['proxima_visita'] ?? ''}'.compareTo('${b['proxima_visita'] ?? ''}'));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SectionTitle('Agenda de visitas'),
        if (agenda.isEmpty)
          const EmptyState(text: 'No hay visitas programadas.')
        else
          ...agenda.map(
            (item) => SimpleCard(
              icon: Icons.event_available_outlined,
              title: '${item['nombres'] ?? ''} ${item['apellidos'] ?? ''}',
              subtitle: '${item['nombre_negocio'] ?? item['tipo_negocio'] ?? 'Negocio'}\n${item['direccion_negocio'] ?? item['distrito'] ?? '-'}',
              trailing: StatusChip(label: dateText(item['proxima_visita']), color: visitColor(item['estado_visita'])),
              extra: {
                'Etapa': '${item['etapa_venta'] ?? stageFromVisit(item['estado_visita'])}',
                'Telefono': '${item['telefono'] ?? '-'}',
              },
            ),
          ),
        const SizedBox(height: 12),
        const SectionTitle('Ruta sugerida'),
        if (agenda.isEmpty)
          const EmptyState(text: 'Agrega prospectos o reagenda visitas para formar tu ruta.')
        else
          ...agenda.take(5).map(
                (item) => CustomerCard(
                  item: item,
                  actions: [
                    OutlinedButton.icon(
                      onPressed: () => showMapDialog(context, item),
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('Mapa'),
                    ),
                    FilledButton.icon(
                      onPressed: () => openVisitDialog(context, item, onVisit),
                      icon: const Icon(Icons.check),
                      label: const Text('Atender'),
                    ),
                  ],
                ),
              ),
      ],
    );
  }
}

class ProspectFormPage extends StatefulWidget {
  const ProspectFormPage({super.key});

  @override
  State<ProspectFormPage> createState() => _ProspectFormPageState();
}

class _ProspectFormPageState extends State<ProspectFormPage> {
  final formKey = GlobalKey<FormState>();
  final nombres = TextEditingController();
  final apellidos = TextEditingController();
  final documento = TextEditingController();
  final telefono = TextEditingController();
  final distrito = TextEditingController();
  final tipoNegocio = TextEditingController();
  final nombreNegocio = TextEditingController();
  final direccion = TextEditingController();
  final monto = TextEditingController();

  @override
  void dispose() {
    nombres.dispose();
    apellidos.dispose();
    documento.dispose();
    telefono.dispose();
    distrito.dispose();
    tipoNegocio.dispose();
    nombreNegocio.dispose();
    direccion.dispose();
    monto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nuevo prospecto')),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            field(nombres, 'Nombres', Icons.person_outline),
            field(apellidos, 'Apellidos', Icons.person_outline),
            field(documento, 'DNI', Icons.badge_outlined, keyboard: TextInputType.number),
            field(telefono, 'Telefono', Icons.call_outlined, keyboard: TextInputType.phone),
            field(distrito, 'Distrito', Icons.place_outlined),
            field(tipoNegocio, 'Tipo de negocio', Icons.storefront_outlined),
            field(nombreNegocio, 'Nombre del negocio', Icons.business_outlined),
            field(direccion, 'Direccion del negocio', Icons.map_outlined),
            field(monto, 'Monto estimado', Icons.payments_outlined, keyboard: TextInputType.number),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                FocusScope.of(context).unfocus();
                Navigator.of(context).pop({
                  'nombres': nombres.text.trim(),
                  'apellidos': apellidos.text.trim(),
                  'numero_documento': documento.text.trim(),
                  'telefono': telefono.text.trim(),
                  'distrito': distrito.text.trim(),
                  'tipo_negocio': tipoNegocio.text.trim(),
                  'nombre_negocio': nombreNegocio.text.trim(),
                  'direccion_negocio': direccion.text.trim(),
                  'monto_credito': number(monto.text),
                  'proxima_visita': DateTime.now().add(const Duration(days: 1)).toIso8601String(),
                });
              },
              icon: const Icon(Icons.save_outlined),
              label: const Text('Agregar a cartera'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.red, minimumSize: const Size.fromHeight(52)),
            ),
          ],
        ),
      ),
    );
  }

  Widget field(TextEditingController controller, String label, IconData icon, {TextInputType? keyboard}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboard,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        validator: (value) => value == null || value.trim().isEmpty ? 'Campo requerido' : null,
      ),
    );
  }
}

class FieldSheetFormPage extends StatefulWidget {
  const FieldSheetFormPage({super.key, required this.cliente});

  final Map<String, dynamic> cliente;

  @override
  State<FieldSheetFormPage> createState() => _FieldSheetFormPageState();
}

class _FieldSheetFormPageState extends State<FieldSheetFormPage> {
  bool negocioVerificado = true;
  bool consistenciaCuenta = true;
  String antiguedad = '1_a_3_anios';
  String tenencia = 'alquilado_con_contrato';
  String ventas = '151_a_300';
  String gastos = 'menos_50pct';
  String deuda = 'no';
  String pandero = 'no';
  String stock = 'moderado';
  String activos = 'al_menos_uno';
  String caracter = 'sin_penalidad';
  final monto = TextEditingController();
  final plazo = TextEditingController(text: '12');

  @override
  void initState() {
    super.initState();
    monto.text = '${number(widget.cliente['monto_credito'] ?? widget.cliente['monto_hipotesis']).round()}';
  }

  @override
  void dispose() {
    monto.dispose();
    plazo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scoring = calculateFieldScoring(scoringInput());

    return Scaffold(
      appBar: AppBar(title: const Text('Evaluacion de campo')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionTitle('Oferta precargada'),
                  InfoRow(label: 'Score transaccional', value: '${number(widget.cliente['score_transaccional']).round()}/800'),
                  InfoRow(label: 'Segmento preliminar', value: '${widget.cliente['segmento'] ?? '-'}'),
                  InfoRow(label: 'Monto hipotesis', value: money(widget.cliente['monto_hipotesis'] ?? widget.cliente['monto_credito'])),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            value: negocioVerificado,
            onChanged: (value) => setState(() => negocioVerificado = value),
            title: const Text('F1 - Negocio verificado'),
          ),
          SwitchListTile(
            value: consistenciaCuenta,
            onChanged: (value) => setState(() => consistenciaCuenta = value),
            title: const Text('F2 - Consistencia con cuenta'),
          ),
          pick('Antiguedad', antiguedad, {
            'menos_1_anio': 'Menos de 1 anio',
            '1_a_3_anios': '1 a 3 anios',
            'mas_3_anios': 'Mas de 3 anios',
          }, (value) => antiguedad = value),
          pick('Tenencia local', tenencia, {
            'alquilado_sin_contrato': 'Alquilado sin contrato',
            'alquilado_con_contrato': 'Alquilado con contrato',
            'propio': 'Propio',
          }, (value) => tenencia = value),
          pick('Ventas diarias', ventas, {
            'menos_50': 'Menos de S/ 50',
            '50_a_150': 'S/ 50 a S/ 150',
            '151_a_300': 'S/ 151 a S/ 300',
            'mas_300': 'Mas de S/ 300',
          }, (value) => ventas = value),
          pick('Gastos', gastos, {
            'mas_80pct': 'Mas del 80%',
            '50_a_80pct': '50% a 80%',
            'menos_50pct': 'Menos del 50%',
          }, (value) => gastos = value),
          pick('Deuda informal', deuda, {
            'si_significativa': 'Si, significativa',
            'si_menor': 'Si, menor',
            'no': 'No',
          }, (value) => deuda = value),
          pick('Pandero o junta', pandero, {
            'si_mayor_cuota': 'Si, cuota alta',
            'si_menor_cuota': 'Si, cuota menor',
            'no': 'No',
          }, (value) => pandero = value),
          pick('Stock visible', stock, {
            'escaso': 'Escaso',
            'moderado': 'Moderado',
            'abundante': 'Abundante',
          }, (value) => stock = value),
          pick('Activos del hogar', activos, {
            'ninguno': 'Ninguno',
            'al_menos_uno': 'Al menos uno',
          }, (value) => activos = value),
          pick('Caracter del cliente', caracter, {
            'sin_penalidad': 'Sin penalidad',
            'alerta': 'Alerta',
            'veto': 'VETO',
          }, (value) => caracter = value),
          TextField(
            controller: monto,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Monto propuesto', prefixText: 'S/ '),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: plazo,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Plazo meses'),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionTitle('Resumen para comite'),
                  InfoRow(label: 'F1 negocio', value: '${scoring.ptsF1} pts'),
                  InfoRow(label: 'F2 pago', value: '${scoring.ptsF2} pts'),
                  InfoRow(label: 'F3 deuda', value: '${scoring.ptsF3} pts'),
                  InfoRow(label: 'F4 activos', value: '${scoring.ptsF4} pts'),
                  InfoRow(label: 'Score campo', value: '${scoring.scoreCampo}/200'),
                  InfoRow(label: 'Score final', value: '${scoring.scoreFinal}/1000'),
                  InfoRow(label: 'Segmento', value: scoring.segmento),
                  InfoRow(label: 'Monto maximo', value: money(scoring.montoMaximo)),
                  InfoRow(label: 'Cuota estimada', value: money(scoring.cuotaEstimada)),
                  InfoRow(label: 'Recomendacion', value: recommendationText(scoring.recomendacion)),
                  if (scoring.descalificado)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(scoring.motivo, style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w800)),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () {
              FocusScope.of(context).unfocus();
              Navigator.of(context).pop({
                'negocio_verificado': negocioVerificado,
                'antiguedad_negocio': antiguedad,
                'tenencia_local': tenencia,
                'ventas_diarias_rango': ventas,
                'ratio_gastos': gastos,
                'consistencia_cuenta': consistenciaCuenta,
                'tiene_deuda_informal': deuda,
                'participa_pandero': pandero,
                'stock_visible': stock,
                'activos_hogar': activos,
                'caracter_resultado': caracter,
                'pts_f1': scoring.ptsF1,
                'pts_f2': scoring.ptsF2,
                'pts_f3': scoring.ptsF3,
                'pts_f4': scoring.ptsF4,
                'score_campo': scoring.scoreCampo,
                'score_final': scoring.scoreFinal,
                'segmento_resultante': scoring.segmento,
                'monto_maximo': scoring.montoMaximo,
                'monto_propuesto': number(monto.text),
                'plazo_meses': number(plazo.text).round(),
                'cuota_estimada': scoring.cuotaEstimada,
                'recomendacion': scoring.recomendacion,
                'descalificado': scoring.descalificado,
                'motivo_descalificacion': scoring.motivo,
              });
            },
            icon: const Icon(Icons.send_outlined),
            label: const Text('Enviar al comite'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.red, minimumSize: const Size.fromHeight(52)),
          ),
        ],
      ),
    );
  }

  Widget pick(String label, String value, Map<String, String> items, void Function(String) onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(labelText: label),
        items: items.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
        onChanged: (newValue) => setState(() => onChanged(newValue ?? value)),
      ),
    );
  }

  FieldScoringInput scoringInput() {
    return FieldScoringInput(
      scoreTransaccional: number(widget.cliente['score_transaccional']).round(),
      ingresoPromedioCuenta: number(widget.cliente['ingreso_promedio_cuenta']).toDouble(),
      negocioVerificado: negocioVerificado,
      antiguedadNegocio: antiguedad,
      tenenciaLocal: tenencia,
      ventasDiariasRango: ventas,
      ratioGastos: gastos,
      consistenciaCuenta: consistenciaCuenta,
      tieneDeudaInformal: deuda,
      participaPandero: pandero,
      stockVisible: stock,
      activosHogar: activos,
      caracterResultado: caracter,
      montoPropuesto: number(monto.text).toDouble(),
      plazoMeses: number(plazo.text).round(),
    );
  }
}

class DocumentsPage extends StatelessWidget {
  const DocumentsPage({super.key, required this.cliente, required this.onAddDocument});

  final Map<String, dynamic> cliente;
  final Future<void> Function(String) onAddDocument;

  @override
  Widget build(BuildContext context) {
    const docs = {
      'dni_anverso': 'DNI anverso',
      'dni_reverso': 'DNI reverso',
      'recibo_servicios': 'Recibo de servicios',
      'foto_negocio': 'Foto del negocio',
      'contrato_arrendamiento': 'Contrato de alquiler',
      'firma_cliente': 'Firma o consentimiento',
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Documentos')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${cliente['nombres'] ?? ''} ${cliente['apellidos'] ?? ''}',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
          ),
          const SizedBox(height: 12),
          ...docs.entries.map(
            (doc) => SimpleCard(
              icon: Icons.description_outlined,
              title: doc.value,
              subtitle: 'Marca este requisito como recibido en campo.',
              trailing: IconButton.filledTonal(
                onPressed: () async => onAddDocument(doc.key),
                icon: const Icon(Icons.check),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ApplicationFormPage extends StatefulWidget {
  const ApplicationFormPage({
    super.key,
    required this.cliente,
    required this.productos,
    this.onlySimulate = false,
  });

  final Map<String, dynamic> cliente;
  final List<Map<String, dynamic>> productos;
  final bool onlySimulate;

  @override
  State<ApplicationFormPage> createState() => _ApplicationFormPageState();
}

class _ApplicationFormPageState extends State<ApplicationFormPage> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController montoController;
  final plazoController = TextEditingController(text: '12');
  final destinoController = TextEditingController();
  Map<String, dynamic>? producto;

  @override
  void initState() {
    super.initState();
    montoController = TextEditingController(
      text: '${number(widget.cliente['monto_credito'] ?? widget.cliente['monto_hipotesis']).round()}',
    );
    producto = widget.productos.isEmpty ? null : widget.productos.first;
  }

  @override
  void dispose() {
    montoController.dispose();
    plazoController.dispose();
    destinoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final monto = number(montoController.text);
    final plazo = number(plazoController.text).round().clamp(1, 120).toInt();
    final tea = number(producto?['tea_min'] ?? widget.cliente['tea_referencial'] ?? 28);
    final cuota = estimatePayment(monto, plazo, tea);

    return Scaffold(
      appBar: AppBar(title: const Text('Nueva solicitud')),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '${widget.cliente['nombres'] ?? ''} ${widget.cliente['apellidos'] ?? ''}',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<Map<String, dynamic>>(
              value: producto,
              decoration: const InputDecoration(labelText: 'Producto'),
              items: widget.productos
                  .map((item) => DropdownMenuItem(value: item, child: Text('${item['nombre'] ?? 'Credito'}')))
                  .toList(),
              onChanged: (value) => setState(() => producto = value),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: montoController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Monto solicitado', prefixText: 'S/ '),
              validator: (value) => number(value) <= 0 ? 'Ingresa un monto valido' : null,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: plazoController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Plazo en meses'),
              validator: (value) => number(value) <= 0 ? 'Ingresa un plazo valido' : null,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: destinoController,
              decoration: const InputDecoration(labelText: 'Destino del credito'),
              validator: (value) => value == null || value.trim().isEmpty ? 'Indica el destino' : null,
            ),
            const SizedBox(height: 16),
            MetricCard(
              label: 'Cuota estimada',
              value: money(cuota),
              icon: Icons.calculate_outlined,
              subtitle: 'TEA referencial ${tea.toStringAsFixed(2)}%',
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                FocusScope.of(context).unfocus();
                Navigator.of(context).pop({
                  'producto_id': producto?['id'],
                  'monto': monto,
                  'plazo': plazo,
                  'destino': destinoController.text.trim(),
                  'tea': tea,
                  'cuota': cuota,
                });
              },
              icon: Icon(widget.onlySimulate ? Icons.check : Icons.send_outlined),
              label: Text(widget.onlySimulate ? 'Usar simulacion' : 'Enviar solicitud'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.red, minimumSize: const Size.fromHeight(52)),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> openVisitDialog(
  BuildContext context,
  Map<String, dynamic> item,
  Future<void> Function(Map<String, dynamic>, String, String) onVisit,
) async {
  var state = '${item['estado_visita'] ?? 'visitado'}';
  var note = '${item['observacion_visita'] ?? ''}';
  var saving = false;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setLocalState) => AlertDialog(
        title: const Text('Registrar visita'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: state,
                decoration: const InputDecoration(labelText: 'Resultado'),
                items: const [
                  DropdownMenuItem(value: 'pendiente', child: Text('Pendiente')),
                  DropdownMenuItem(value: 'visitado', child: Text('Visitado')),
                  DropdownMenuItem(value: 'no_encontrado', child: Text('No encontrado')),
                  DropdownMenuItem(value: 'reagendado', child: Text('Reagendado')),
                  DropdownMenuItem(value: 'negocio_cerrado', child: Text('Negocio cerrado')),
                ],
                onChanged: saving ? null : (value) => setLocalState(() => state = value ?? state),
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: note,
                maxLines: 3,
                maxLength: 200,
                enabled: !saving,
                decoration: const InputDecoration(labelText: 'Observacion'),
                onChanged: (value) => note = value,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: saving
                ? null
                : () async {
                    FocusScope.of(dialogContext).unfocus();
                    setLocalState(() => saving = true);
                    try {
                      await onVisit(item, state, note.trim());
                      if (dialogContext.mounted) Navigator.of(dialogContext).pop();
                    } catch (e) {
                      if (!dialogContext.mounted) return;
                      setLocalState(() => saving = false);
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(content: Text('No se pudo guardar la visita: $e')),
                      );
                    }
                  },
            child: saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Guardar'),
          ),
        ],
      ),
    ),
  );
}

class CustomerCard extends StatelessWidget {
  const CustomerCard({super.key, required this.item, this.actions = const []});

  final Map<String, dynamic> item;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final name = '${item['nombres'] ?? ''} ${item['apellidos'] ?? ''}'.trim();
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: priorityColor(item['prioridad']).withOpacity(.12),
                  child: Icon(Icons.storefront_outlined, color: priorityColor(item['prioridad'])),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isEmpty ? 'Cliente' : name,
                        style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.ink),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${item['nombre_negocio'] ?? item['tipo_negocio'] ?? 'Negocio'} | ${item['distrito'] ?? '-'}',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                StatusChip(label: '${item['estado_visita'] ?? 'pendiente'}', color: visitColor(item['estado_visita'])),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                StatusChip(label: '${item['tipo_gestion'] ?? 'Gestion'}', color: AppColors.blue),
                StatusChip(label: 'Score ${item['score_prioridad'] ?? '-'}', color: AppColors.gold),
                StatusChip(label: money(item['monto_credito'] ?? item['monto_hipotesis']), color: AppColors.green),
              ],
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                children: actions
                    .map((button) => Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: button,
                          ),
                        ))
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ApplicationCard extends StatelessWidget {
  const ApplicationCard({super.key, required this.item, this.showDetail = false});

  final Map<String, dynamic> item;
  final bool showDetail;

  @override
  Widget build(BuildContext context) {
    final cliente = item['clientes'] is Map ? Map<String, dynamic>.from(item['clientes']) : <String, dynamic>{};
    final name = '${cliente['nombres'] ?? 'Cliente'} ${cliente['apellidos'] ?? ''}'.trim();
    return SimpleCard(
      icon: Icons.assignment_outlined,
      title: item['numero_expediente'] ?? 'Solicitud de credito',
      subtitle: '$name\n${item['destino_credito'] ?? '-'}',
      trailing: StatusChip(label: '${item['estado'] ?? 'borrador'}', color: applicationColor(item['estado'])),
      extra: showDetail
          ? {
              'Monto': money(item['monto_solicitado']),
              'Plazo': '${item['plazo_meses'] ?? '-'} meses',
              'Fecha': dateText(item['created_at']),
            }
          : null,
    );
  }
}

class SimpleCard extends StatelessWidget {
  const SimpleCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.extra,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final Map<String, String>? extra;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: AppColors.red),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      Text(subtitle, style: const TextStyle(color: AppColors.muted, height: 1.35)),
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            if (extra != null) ...[
              const Divider(height: 22),
              ...extra!.entries.map((row) => InfoRow(label: row.key, value: row.value)),
            ],
          ],
        ),
      ),
    );
  }
}

class FunnelView extends StatelessWidget {
  const FunnelView({super.key, required this.cartera, required this.solicitudes});

  final List<Map<String, dynamic>> cartera;
  final List<Map<String, dynamic>> solicitudes;

  @override
  Widget build(BuildContext context) {
    final stages = <String, int>{
      'Pendiente': cartera.where((item) => '${item['estado_visita'] ?? 'pendiente'}' == 'pendiente').length,
      'Contactado': cartera.where((item) => '${item['estado_visita']}' == 'visitado').length,
      'Interesado': cartera.where((item) => '${item['etapa_venta']}' == 'Evaluado').length,
      'Solicitud': solicitudes.length,
      'Cerrado': cartera.where((item) => '${item['estado_visita']}' == 'negocio_cerrado').length,
    };
    final total = (cartera.length + solicitudes.length).clamp(1, 999);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: stages.entries
              .map(
                (entry) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      SizedBox(width: 88, child: Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w700))),
                      Expanded(
                        child: LinearProgressIndicator(
                          value: (entry.value / total).clamp(0, 1).toDouble(),
                          color: entry.key == 'Cerrado' ? AppColors.green : AppColors.red,
                          backgroundColor: const Color(0xFFE1E5EA),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text('${entry.value}', style: const TextStyle(fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: compact ? 34 : 48,
          height: compact ? 34 : 48,
          decoration: BoxDecoration(
            color: AppColors.red,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.account_balance, color: Colors.white),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Caja del Santa',
              style: TextStyle(
                color: compact ? Colors.white : AppColors.ink,
                fontWeight: FontWeight.w900,
                fontSize: compact ? 16 : 20,
              ),
            ),
            if (!compact)
              const Text('App de asesores', style: TextStyle(color: AppColors.muted)),
          ],
        ),
      ],
    );
  }
}

class HeroPanel extends StatelessWidget {
  const HeroPanel({super.key, required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.red,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.work_outline, color: Colors.white, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20)),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class MetricCard extends StatelessWidget {
  const MetricCard({super.key, required this.label, required this.value, required this.icon, this.subtitle});

  final String label;
  final String value;
  final IconData icon;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.red),
            const SizedBox(height: 10),
            Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.ink)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(color: AppColors.muted)),
            if (subtitle != null) ...[
              const SizedBox(height: 3),
              Text(subtitle!, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            ],
          ],
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900, color: AppColors.ink),
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: const TextStyle(color: AppColors.muted)),
          ),
          Expanded(child: Text(value, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            const Icon(Icons.inbox_outlined, color: AppColors.muted),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(color: AppColors.muted))),
          ],
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, required this.onRetry});

  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, color: AppColors.red, size: 48),
            const SizedBox(height: 12),
            const Text('No se pudo cargar la informacion', style: TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(error, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 18),
            FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}

void showContactDialog(BuildContext context, Map<String, dynamic> item) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Contactar cliente'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InfoRow(label: 'Telefono', value: '${item['telefono'] ?? '-'}'),
          InfoRow(label: 'Cliente', value: '${item['nombres'] ?? ''} ${item['apellidos'] ?? ''}'),
          const SizedBox(height: 8),
          const Text('Usa este dato para llamada o WhatsApp desde el equipo del asesor.'),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cerrar')),
      ],
    ),
  );
}

void showMapDialog(BuildContext context, Map<String, dynamic> item) {
  final lat = item['lat_negocio'];
  final lng = item['lng_negocio'];
  final hasCoords = lat != null && lng != null;
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Ubicacion de visita'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InfoRow(label: 'Direccion', value: '${item['direccion_negocio'] ?? '-'}'),
          InfoRow(label: 'Distrito', value: '${item['distrito'] ?? '-'}'),
          if (hasCoords) InfoRow(label: 'Coordenadas', value: '$lat, $lng'),
          const SizedBox(height: 8),
          Text(
            hasCoords ? 'Ruta lista para abrir en mapas.' : 'Este cliente aun no tiene coordenadas registradas.',
            style: const TextStyle(color: AppColors.muted),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cerrar')),
      ],
    ),
  );
}

String stageFromVisit(Object? state) {
  switch ('$state') {
    case 'visitado':
      return 'Contactado';
    case 'reagendado':
      return 'Reagendado';
    case 'negocio_cerrado':
      return 'Solicitud enviada';
    case 'no_encontrado':
      return 'No ubicado';
    default:
      return 'Pendiente';
  }
}

String recommendation(int score) {
  if (score >= 85) return 'Aprobar';
  if (score >= 70) return 'Aprobar con monto reducido';
  if (score >= 55) return 'Elevar a comite';
  return 'Rechazar';
}

String recommendationCode(int score) {
  if (score >= 85) return 'aprobar';
  if (score >= 70) return 'aprobar_monto_reducido';
  if (score >= 55) return 'elevar_comite';
  return 'rechazar';
}

String recommendationText(Object? value) {
  switch ('$value') {
    case 'aprobar':
      return 'Aprobar';
    case 'aprobar_monto_reducido':
      return 'Aprobar monto reducido';
    case 'elevar_comite':
      return 'Elevar a comite';
    case 'rechazar':
      return 'Rechazar';
    default:
      return '$value';
  }
}

num number(Object? value) {
  if (value == null) return 0;
  if (value is num) return value;
  return num.tryParse('$value'.replaceAll(',', '.')) ?? 0;
}

String money(Object? value) {
  final amount = number(value);
  return 'S/ ${amount.toStringAsFixed(2)}';
}

String dateText(Object? value) {
  if (value == null) return '-';
  final date = DateTime.tryParse('$value');
  if (date == null) return '$value';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

num estimatePayment(num amount, int months, num tea) {
  if (amount <= 0 || months <= 0) return 0;
  final monthlyRate = (tea / 100) / 12;
  if (monthlyRate <= 0) return amount / months;
  final factor = powNum(1 + monthlyRate, months);
  return amount * monthlyRate * factor / (factor - 1);
}

num powNum(num base, int exp) {
  var result = 1.0;
  for (var i = 0; i < exp; i++) {
    result *= base;
  }
  return result;
}

Color priorityColor(Object? value) {
  switch ('$value') {
    case 'alta':
      return AppColors.red;
    case 'media':
      return AppColors.gold;
    default:
      return AppColors.blue;
  }
}

Color visitColor(Object? value) {
  switch ('$value') {
    case 'visitado':
      return AppColors.blue;
    case 'negocio_cerrado':
      return AppColors.green;
    case 'no_encontrado':
      return AppColors.red;
    case 'reagendado':
      return AppColors.gold;
    default:
      return AppColors.muted;
  }
}

Color applicationColor(Object? value) {
  switch ('$value') {
    case 'aprobado':
    case 'desembolsado':
      return AppColors.green;
    case 'rechazado':
      return AppColors.red;
    case 'en_evaluacion':
    case 'recibido_comite':
      return AppColors.blue;
    default:
      return AppColors.gold;
  }
}
