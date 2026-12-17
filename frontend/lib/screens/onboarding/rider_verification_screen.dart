import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../home/home_screen.dart';

class RiderVerificationScreen extends StatefulWidget {
  const RiderVerificationScreen({super.key});

  @override
  State<RiderVerificationScreen> createState() => _RiderVerificationScreenState();
}

class _RiderVerificationScreenState extends State<RiderVerificationScreen> {
  final _licenseController = TextEditingController();
  final _regController = TextEditingController();
  final _makeController = TextEditingController();
  final _modelController = TextEditingController();
  final _colorController = TextEditingController();
  String _vehicleType = 'car';
  bool _licenseUploaded = false;
  bool _selfieMatched = false;
  bool _insuranceUploaded = false;
  bool _submitting = false;

  @override
  void dispose() {
    _licenseController.dispose();
    _regController.dispose();
    _makeController.dispose();
    _modelController.dispose();
    _colorController.dispose();
    super.dispose();
  }

  bool get _canSubmit => _licenseUploaded && _selfieMatched && _insuranceUploaded && _regController.text.trim().isNotEmpty && _makeController.text.trim().isNotEmpty;

  Future<void> _submit() async {
    if (!_canSubmit) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Complete required verification items to continue.')));
      return;
    }
    setState(() => _submitting = true);
    // Demo/local verification: mark verified. Real app would upload docs + await review.
    await context.read<AuthProvider>().setRiderVerified(true);
    if (!mounted) return;
    setState(() => _submitting = false);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Verification submitted'),
        content: const Text('Your rider details were saved. For this demo build you are marked Verified so you can offer rides.'),
        actions: [TextButton(onPressed: () { Navigator.of(ctx).pop(); Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const HomeScreen()), (_) => false); }, child: const Text('Go to home'))],
      ),
    );
  }

  void _skipForNow() {
    Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const HomeScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rider verification')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Verify to offer rides', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text('Passengers see verified riders first. You can browse as a passenger while unverified.', style: TextStyle(color: AppTheme.textSecondary)),
          const SizedBox(height: 20),
          _section('Driving licence', [
            _checkTile('Licence uploaded', _licenseUploaded, (v) => setState(() => _licenseUploaded = v), subtitle: 'Upload a clear photo of your driving licence'),
            _checkTile('Selfie match', _selfieMatched, (v) => setState(() => _selfieMatched = v), subtitle: 'Take a selfie to match your licence'),
            TextField(controller: _licenseController, decoration: const InputDecoration(labelText: 'Licence number (optional)')),
          ]),
          const SizedBox(height: 16),
          _section('Vehicle details', [
            Row(children: [
              ChoiceChip(label: const Text('Car'), selected: _vehicleType == 'car', onSelected: (_) => setState(() => _vehicleType = 'car')),
              const SizedBox(width: 8),
              ChoiceChip(label: const Text('Bike'), selected: _vehicleType == 'bike', onSelected: (_) => setState(() => _vehicleType = 'bike')),
            ]),
            const SizedBox(height: 12),
            TextField(controller: _regController, decoration: const InputDecoration(labelText: 'Registration number *')),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextField(controller: _makeController, decoration: const InputDecoration(labelText: 'Make *'))),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: _modelController, decoration: const InputDecoration(labelText: 'Model'))),
            ]),
            const SizedBox(height: 10),
            TextField(controller: _colorController, decoration: const InputDecoration(labelText: 'Colour')),
          ]),
          const SizedBox(height: 16),
          _section('Insurance', [
            _checkTile('Insurance uploaded', _insuranceUploaded, (v) => setState(() => _insuranceUploaded = v), subtitle: 'Valid vehicle insurance document'),
          ]),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.amber.shade50, borderRadius: BorderRadius.circular(12)),
            child: const Row(children: [Icon(Icons.info_outline, color: Colors.amber), SizedBox(width: 10), Expanded(child: Text('Status: will be marked Verified after submit (demo). Real builds use review.', style: TextStyle(fontSize: 13)))]),
          ),
          const SizedBox(height: 20),
          SizedBox(width: double.infinity, height: 52, child: ElevatedButton(onPressed: _submitting ? null : _submit, style: ElevatedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), child: _submitting ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Submit verification', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)))),
          const SizedBox(height: 8),
          Center(child: TextButton(onPressed: _skipForNow, child: const Text('Skip for now (browse as passenger)'))),
        ]),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)), const SizedBox(height: 10), ...children]),
    );
  }

  Widget _checkTile(String title, bool value, ValueChanged<bool> onChanged, {String? subtitle}) {
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: (v) => onChanged(v ?? false),
      title: Text(title),
      subtitle: subtitle != null ? Text(subtitle, style: const TextStyle(fontSize: 12)) : null,
      controlAffinity: ListTileControlAffinity.leading,
      activeColor: AppTheme.primaryColor,
    );
  }
}
