import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../models/item.dart';
import '../state/app_state.dart';
import '../utils/date_utils.dart';
import '../utils/urgency.dart';
import 'barcode_scanner_screen.dart';

enum AddMode { manual, ocr, barcode }

class ItemFormScreen extends StatefulWidget {
  const ItemFormScreen({
    super.key,
    this.item,
    this.startWith = AddMode.manual,
    this.prefillName,
    this.prefillCategory,
  });
  final Item? item;
  final AddMode startWith;
  final String? prefillName;
  final ItemCategory? prefillCategory;

  @override
  State<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends State<ItemFormScreen> {
  late Item _item;
  late final TextEditingController _name, _unit, _price;
  bool _busy = false;
  bool get _isEdit => widget.item != null;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _item = widget.item?.copy() ?? app.newItem(category: widget.prefillCategory ?? ItemCategory.fresh);
    _name = TextEditingController(text: widget.item?.name ?? widget.prefillName ?? '');
    _unit = TextEditingController(text: _item.unit);
    _price = TextEditingController(text: _item.unitPrice?.toStringAsFixed(0) ?? '');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.startWith == AddMode.ocr) _scanLabel();
      if (widget.startWith == AddMode.barcode) _scanBarcode();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    _price.dispose();
    super.dispose();
  }

  void _snack(String m, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m), action: action, duration: const Duration(seconds: 5)));
  }

  // ---------- รูปภาพ / OCR / บาร์โค้ด ----------
  Future<ImageSource?> _askSource() => showModalBottomSheet<ImageSource>(
        context: context,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
                leading: const Icon(Icons.photo_camera),
                title: const Text('ถ่ายรูป'),
                onTap: () => Navigator.pop(c, ImageSource.camera)),
            ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('เลือกจากคลังภาพ'),
                onTap: () => Navigator.pop(c, ImageSource.gallery)),
          ]),
        ),
      );

  Future<String?> _capture(ImageSource src) async {
    final x = await ImagePicker().pickImage(source: src, maxWidth: 2000, imageQuality: 85);
    if (x == null) return null;
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/photos');
    await folder.create(recursive: true);
    final path = '${folder.path}/${_item.id}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(x.path).copy(path);
    return path;
  }

  Future<void> _takeItemPhoto() async {
    final src = await _askSource();
    if (src == null) return;
    final p = await _capture(src);
    if (p != null) setState(() => _item.photoPath = p);
  }

  Future<void> _scanLabel() async {
    final ocr = context.read<AppState>().ocr;
    final src = await _askSource();
    if (src == null) return;
    final path = await _capture(src);
    if (path == null) return;
    setState(() => _busy = true);
    try {
      final r = await ocr.scan(path);
      if (!mounted) return;
      setState(() {
        _item.photoPath ??= path; // ใช้รูปฉลากเป็นรูปสินค้าไปเลย
        if (r.name != null && _name.text.trim().isEmpty) _name.text = r.name!;
        if (r.expiry != null) _item.expiryDate = r.expiry;
        if (r.mfg != null) _item.mfgDate = r.mfg;
        if (r.paoMonths != null) _item.paoMonths = r.paoMonths;
      });
      final pao = r.paoMonths != null ? ' · PAO ${r.paoMonths}M' : '';
      _snack(r.expiry != null || r.paoMonths != null
          ? 'อ่านฉลากแล้ว: EXP ${thDate(r.expiry)}$pao — โปรดตรวจสอบอีกครั้ง'
          : 'อ่านวันที่ไม่ได้ ลองถ่ายใกล้ ๆ ให้ชัดและไม่สะท้อนแสง หรือเลือกวันที่เอง');
    } catch (e) {
      _snack('สแกนไม่สำเร็จ: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scanBarcode() async {
    final app = context.read<AppState>();
    final code = await Navigator.push<String>(
        context, MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()));
    if (code == null || !mounted) return;
    setState(() {
      _item.barcode = code;
      _busy = true;
    });

    final mem = app.recallBarcode(code);
    if (mem != null) {
      setState(() {
        _name.text = (mem['name'] ?? _name.text) as String;
        _item.category = enumFrom(ItemCategory.values, mem['category'], _item.category);
        _item.location = enumFrom(StorageLocation.values, mem['location'], _item.location);
        _item.paoMonths = (mem['paoMonths'] as num?)?.toInt();
        _unit.text = (mem['unit'] ?? _unit.text) as String;
        final p = (mem['unitPrice'] as num?)?.toDouble();
        if (p != null) _price.text = p.toStringAsFixed(0);
      });
    } else {
      final name = await app.barcode.lookupName(code);
      if (name != null && mounted) setState(() => _name.text = name);
    }
    if (!mounted) return;
    setState(() => _busy = false);

    // กันซื้อซ้ำ
    final dup = app.activeItems.where((i) => i.barcode == code && i.id != _item.id).toList();
    if (dup.isNotEmpty) {
      final qty = dup.fold<int>(0, (s, i) => s + i.quantity);
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.inventory, color: Colors.orange),
          title: const Text('มีสินค้านี้ในบ้านแล้ว'),
          content: Text('มีอยู่ $qty ชิ้น ใกล้หมดที่สุด ${countdownLabel(dup.first.daysLeft)} '
              '(${dup.first.location.label})'),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('รับทราบ'))],
        ),
      );
    }
    _snack(mem != null ? 'เคยบันทึกสินค้านี้แล้ว เติมข้อมูลให้อัตโนมัติ' : 'ต่อไป: สแกนวันหมดอายุบนฉลาก',
        action: SnackBarAction(label: 'สแกนวันที่', onPressed: _scanLabel));
  }

  // ---------- บันทึก ----------
  Future<void> _save() async {
    final app = context.read<AppState>();
    final name = _name.text.trim();
    if (name.isEmpty) {
      _snack('กรุณาใส่ชื่อสินค้า');
      return;
    }
    if (_item.effectiveExpiry == null && _item.paoMonths == null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('ยังไม่ระบุวันหมดอายุ'),
          content: const Text('รายการนี้จะไม่มีการแจ้งเตือน บันทึกต่อไหม?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('กลับไปแก้')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('บันทึก')),
          ],
        ),
      );
      if (ok != true) return;
    }
    _item
      ..name = name
      ..unit = _unit.text.trim().isEmpty ? 'ชิ้น' : _unit.text.trim()
      ..unitPrice = double.tryParse(_price.text.trim());
    await app.saveItem(_item);
    if (mounted) Navigator.pop(context, true);
  }

  // ---------- UI ----------
  Widget _section(String title, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          ...children,
        ]),
      );

  Widget _dateTile(String label, DateTime? value, ValueChanged<DateTime?> onChanged,
          {IconData icon = Icons.event}) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(label),
        subtitle: Text(value == null ? 'แตะเพื่อเลือกวันที่' : thDateLong(value)),
        trailing: value == null
            ? null
            : IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => onChanged(null))),
        onTap: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: value ?? DateTime.now(),
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          );
          if (d != null) setState(() => onChanged(d));
        },
      );

  String _reminderPreview(AppState app) {
    final exp = _item.effectiveExpiry;
    if (exp == null) return 'ยังไม่มีวันหมดอายุ จึงยังไม่ตั้งเตือน';
    final lead = _item.reminderDaysBefore ?? app.settings.leadDaysFor(_item.category);
    final t = hhmm(_item.reminderHour, _item.reminderMinute);
    if (lead == 0) return 'จะเตือนวันที่ ${thDateLong(exp)} เวลา $t';
    return 'จะเตือน ${thDateLong(exp.subtract(Duration(days: lead)))} และ ${thDateLong(exp)} เวลา $t';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final photo = _item.photoPath;
    final leadValues = {...leadOptions, if (_item.reminderDaysBefore != null) _item.reminderDaysBefore!}.toList()
      ..sort();

    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'แก้ไขรายการ' : 'เพิ่มของเข้าบ้าน')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
        if (_busy) const LinearProgressIndicator(),
        const SizedBox(height: 8),
        Row(children: [
          GestureDetector(
            onTap: _takeItemPhoto,
            child: photo != null && File(photo).existsSync()
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.file(File(photo), width: 100, height: 100, fit: BoxFit.cover))
                : Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.add_a_photo, color: Colors.grey),
                      Text('รูปสินค้า', style: TextStyle(color: Colors.grey, fontSize: 12)),
                    ]),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              FilledButton.tonalIcon(
                  onPressed: _busy ? null : _scanLabel,
                  icon: const Icon(Icons.document_scanner),
                  label: const Text('สแกนฉลาก (AI OCR)')),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                  onPressed: _busy ? null : _scanBarcode,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: Text(_item.barcode == null ? 'สแกนบาร์โค้ด' : 'บาร์โค้ด ${_item.barcode}',
                      overflow: TextOverflow.ellipsis)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        TextField(
          controller: _name,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(labelText: 'ชื่อสินค้า *', border: OutlineInputBorder()),
        ),
        _section('หมวดหมู่', [
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final c in ItemCategory.values)
              ChoiceChip(
                avatar: Icon(c.icon, size: 18),
                label: Text(c.label),
                selected: _item.category == c,
                onSelected: (_) => setState(() {
                  _item.category = c;
                  if (!_isEdit) {
                    _item.location = c.defaultLocation;
                    _item.paoMonths = c.usesPaoByDefault ? (_item.paoMonths ?? 12) : null;
                  }
                }),
              ),
          ]),
        ]),
        _section('จุดเก็บในบ้าน', [
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final l in StorageLocation.values)
              ChoiceChip(
                avatar: Icon(l.icon, size: 18),
                label: Text(l.label),
                selected: _item.location == l,
                onSelected: (_) => setState(() => _item.location = l),
              ),
          ]),
        ]),
        _section('วันหมดอายุบนฉลาก (EXP / BBE)', [
          _dateTile('วันหมดอายุ', _item.expiryDate, (d) => _item.expiryDate = d, icon: Icons.event_busy),
          Wrap(spacing: 6, children: [
            for (final (label, days) in const [
              ('+3 วัน', 3), ('+1 สัปดาห์', 7), ('+2 สัปดาห์', 14),
              ('+1 เดือน', 30), ('+6 เดือน', 182), ('+1 ปี', 365),
            ])
              ActionChip(
                label: Text(label),
                onPressed: () => setState(() => _item.expiryDate = today().add(Duration(days: days))),
              ),
          ]),
          _dateTile('วันผลิต (MFG) — ไม่บังคับ', _item.mfgDate, (d) => _item.mfgDate = d,
              icon: Icons.factory_outlined),
        ]),
        _section('อายุหลังเปิดใช้ (PAO)', [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('นับอายุหลังเปิดใช้'),
            subtitle: const Text('สกินแคร์ เครื่องสำอาง ยาหยอดตา ยาน้ำ ฯลฯ'),
            value: _item.paoMonths != null,
            onChanged: (v) => setState(() => _item.paoMonths = v ? 12 : null),
          ),
          if (_item.paoMonths != null) ...[
            Wrap(spacing: 6, children: [
              for (final m in const [1, 3, 6, 9, 12, 18, 24, 36])
                ChoiceChip(
                  label: Text('${m}M'),
                  selected: _item.paoMonths == m,
                  onSelected: (_) => setState(() => _item.paoMonths = m),
                ),
            ]),
            _dateTile('วันที่เปิดใช้', _item.openedDate, (d) => _item.openedDate = d, icon: Icons.lock_open),
            if (_item.openedDate == null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _item.openedDate = today()),
                  icon: const Icon(Icons.today),
                  label: const Text('เปิดใช้วันนี้'),
                ),
              ),
            if (_item.paoExpiry != null)
              Text('ควรใช้ให้หมดภายใน ${thDateLong(_item.paoExpiry!)}',
                  style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600)),
          ],
        ]),
        _section('จำนวนและราคา', [
          Row(children: [
            IconButton.filledTonal(
                onPressed: _item.quantity > 1 ? () => setState(() => _item.quantity--) : null,
                icon: const Icon(Icons.remove)),
            SizedBox(
                width: 40,
                child: Text('${_item.quantity}',
                    textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge)),
            IconButton.filledTonal(
                onPressed: () => setState(() => _item.quantity++), icon: const Icon(Icons.add)),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _unit,
                decoration: const InputDecoration(labelText: 'หน่วย', isDense: true, border: OutlineInputBorder()),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'ราคา/หน่วย ฿', isDense: true, border: OutlineInputBorder()),
              ),
            ),
          ]),
        ]),
        _section('การแจ้งเตือน', [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('เปิดการแจ้งเตือนชิ้นนี้'),
            value: _item.reminderEnabled,
            onChanged: (v) => setState(() => _item.reminderEnabled = v),
          ),
          if (_item.reminderEnabled) ...[
            DropdownButtonFormField<int>(
              initialValue: _item.reminderDaysBefore ?? -1,
              decoration: const InputDecoration(labelText: 'เตือนล่วงหน้า', border: OutlineInputBorder()),
              items: [
                DropdownMenuItem(
                    value: -1,
                    child: Text('ตามค่าหมวด (${leadLabel(app.settings.leadDaysFor(_item.category))})')),
                for (final d in leadValues) DropdownMenuItem(value: d, child: Text(leadLabel(d))),
              ],
              onChanged: (v) => setState(() => _item.reminderDaysBefore = (v == null || v < 0) ? null : v),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.alarm),
              title: const Text('เวลาแจ้งเตือน'),
              trailing: Text(hhmm(_item.reminderHour, _item.reminderMinute),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              onTap: () async {
                final t = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(hour: _item.reminderHour, minute: _item.reminderMinute));
                if (t != null) {
                  setState(() {
                    _item.reminderHour = t.hour;
                    _item.reminderMinute = t.minute;
                  });
                }
              },
            ),
            Text(_reminderPreview(app), style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
          ],
        ]),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _busy ? null : _save,
          icon: const Icon(Icons.save),
          label: const Padding(padding: EdgeInsets.all(12), child: Text('บันทึก')),
        ),
      ]),
    );
  }
}
