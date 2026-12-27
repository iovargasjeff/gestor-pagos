import 'package:flutter/material.dart';
import 'backup.dart';
import 'design.dart';
import 'controls.dart';
import 'store.dart';
import 'device.dart';
import 'home_cards.dart';

class DeviceTools extends StatelessWidget {
  final PaymentStore store;
  const DeviceTools(this.store, {super.key});
  @override
  Widget build(BuildContext context) => CardRows([
    for (final (title, icon, tab) in [
      ('Avisos de vencimiento', Icons.notifications_none_rounded, 0),
      ('Copias de seguridad', Icons.save_alt_rounded, 1),
      ('Widgets', Icons.widgets_outlined, 2),
    ])
      OptionRow(
        title,
        leading: Icon(icon, size: 21),
        trailing: const Glyph('siguiente', size: 17, color: secondary),
        onTap: () => panel<void>(context, (_) => _Tools(store, title, tab)),
      ),
  ]);
}

class _Tools extends StatefulWidget {
  final PaymentStore store;
  final String title;
  final int tab;
  const _Tools(this.store, this.title, this.tab);
  @override
  State<_Tools> createState() => _ToolsState();
}

class _ToolsState extends State<_Tools> with WidgetsBindingObserver {
  bool enabled = false,
      exact = true,
      allowed = false,
      busy = false,
      ready = false;
  int days = 1, minute = 540;
  String message = '';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.tab == 0) load(true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.tab == 0 && state == AppLifecycleState.resumed) load(false);
  }

  Future<void> load(bool first) async {
    final cfg = await device.invokeMapMethod<String, dynamic>('config');
    if (!mounted || cfg == null) return;
    setState(() {
      if (first) {
        enabled = cfg['enabled'];
        days = cfg['days'];
        minute = cfg['minute'];
        ready = true;
      }
      allowed = cfg['allowed'];
      exact = cfg['exact'];
    });
  }

  Future<void> run(Future<String> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      message = await action();
    } catch (_) {
      message =
          'No se pudo completar la operación. Revisa el archivo y los permisos.';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<String> reminder(bool test) async {
    if ((test || enabled) &&
        await device.invokeMethod<bool>('permission') != true) {
      allowed = false;
      return 'Activa las notificaciones de la app en Android.';
    }
    if (test) {
      await device.invokeMethod('test');
      return 'Prueba programada en 5 segundos. Android puede retrasarla.';
    }
    await device.invokeMethod('save', {
      'enabled': enabled,
      'days': days,
      'minute': minute,
    });
    return enabled
        ? 'Avisos guardados para todos los pagos pendientes.'
        : 'Avisos desactivados.';
  }

  Future<String> exportFile() async {
    final store = widget.store;
    final ok = await device.invokeMethod<bool>(
      'export',
      backup(store.data, store.currency),
    );
    return ok == true ? 'Copia guardada.' : '';
  }

  Future<String> restore() async {
    final raw = await device.invokeMethod<String>('import');
    if (raw == null || !mounted) return '';
    final copy = parseBackup(raw);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Reemplazar tus pagos?'),
        content: Text(
          'La copia contiene ${copy.data.services.length} servicios y ${copy.data.payments.length} registros. Reemplazará los ${widget.store.data.services.length} servicios actuales y su historial. Guarda una copia antes de continuar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reemplazar', style: TextStyle(color: danger)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return '';
    await widget.store.restore(copy);
    return 'Copia restaurada.';
  }

  Future<String> pin(int id) async {
    final ok = await device.invokeMethod<bool>('pin', id);
    return ok == true
        ? ''
        : 'Mantén pulsada la pantalla de inicio y busca Gestor de pagos en Widgets.';
  }

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay(hour: minute ~/ 60, minute: minute % 60);
    Widget note(String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Text(text, style: type(13, color: secondary)),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetTitle(widget.title),
        if (widget.tab == 0 && ready) ...[
          CardRows([
            OptionRow(
              'Recordarme pagos',
              trailing: Switch.adaptive(
                value: enabled,
                onChanged: (v) => setState(() => enabled = v),
              ),
            ),
            OptionRow(
              'Anticipación',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: days > 0 ? () => setState(() => days--) : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text(
                    days == 0
                        ? 'Ese día'
                        : days == 1
                        ? '1 día'
                        : '$days días',
                    style: type(14, weight: w6),
                  ),
                  IconButton(
                    onPressed: days < 30 ? () => setState(() => days++) : null,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            ),
            OptionRow(
              'Hora local',
              trailing: Pill(time.format(context)),
              onTap: () async {
                final value = await showTimePicker(
                  context: context,
                  initialTime: time,
                );
                if (mounted && value != null) {
                  setState(() => minute = value.hour * 60 + value.minute);
                }
              },
            ),
          ]),
          note(
            'Del mismo día hasta 30 días antes. Un aviso reúne los vencimientos pendientes de ambas monedas.',
          ),
          if (!exact)
            OptionRow(
              'Permitir hora exacta',
              caption: 'Android puede retrasar los avisos.',
              onTap: () => device.invokeMethod('exact'),
            ),
          if (!allowed)
            OptionRow(
              'Permisos de Android',
              caption: 'Se solicitarán al activar los avisos.',
              onTap: () => device.invokeMethod('settings'),
            ),
          Capsule(
            'Guardar',
            busy ? null : () => run(() => reminder(false)),
            dark: true,
          ),
          const SizedBox(height: 10),
          Capsule(
            'Enviar aviso de prueba',
            busy ? null : () => run(() => reminder(true)),
          ),
        ],
        if (widget.tab == 1) ...[
          CardRows([
            OptionRow(
              'Guardar copia',
              leading: const Icon(Icons.file_download_outlined),
              onTap: () => run(exportFile),
            ),
            OptionRow(
              'Restaurar desde archivo',
              leading: const Icon(Icons.restore_rounded),
              onTap: () => run(restore),
            ),
          ]),
          note(
            'El archivo JSON incluye servicios, importes, pagos y moneda. Los ajustes de avisos se quedan en este celular. Guarda el archivo en un lugar privado porque no está cifrado.',
          ),
        ],
        if (widget.tab == 2) ...[
          CardPreview(widget.store.data, widget.store.currency),
          for (final (i, title, caption) in [
            (0, 'Calendario', 'Flechas y saldo · 4 × 4'),
            (1, 'Próximos pagos', 'Hasta tres pagos · 2 × 2'),
          ]) ...[
            CardRows([
              OptionRow(
                title,
                caption: caption,
                leading: Icon(
                  i == 0
                      ? Icons.calendar_month_outlined
                      : Icons.list_alt_rounded,
                ),
                trailing: const Icon(Icons.add_circle_outline),
                onTap: () => run(() => pin(i)),
              ),
            ]),
            const SizedBox(height: 10),
          ],
          note(
            'Usa las flechas para cambiar de mes en el inicio y toca Hoy para volver al mes actual. Toca el resto del widget para abrir la app.',
          ),
        ],
        if (busy) const LinearProgressIndicator(),
        if (message.isNotEmpty) note(message),
      ],
    );
  }
}
