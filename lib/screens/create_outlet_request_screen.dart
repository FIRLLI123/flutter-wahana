import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/session_manager.dart';
import '../models/order_flow_models.dart';
import '../services/location_service.dart';
import '../theme/wahana_colors.dart';
import '../widgets/neu_box.dart';
import '../widgets/osm_location_picker_sheet.dart';
import 'login_screen.dart';

/// Formulir Pengajuan Outlet Baru (khusus level SALES).
/// Data masuk dengan status PENDING dan harus disetujui via Web.
class CreateOutletRequestScreen extends StatefulWidget {
  const CreateOutletRequestScreen({super.key});

  @override
  State<CreateOutletRequestScreen> createState() =>
      _CreateOutletRequestScreenState();
}

class _CreateOutletRequestScreenState extends State<CreateOutletRequestScreen> {
  final _formKey = GlobalKey<FormState>();

  // 1. Profil Toko
  static const List<String> _pjpDays = <String>[
    'SENIN',
    'SELASA',
    'RABU',
    'KAMIS',
    'JUMAT',
    'SABTU',
    'MINGGU',
  ];
  final _nameCtrl = TextEditingController();
  final _nomorRsCtrl = TextEditingController();
  final _digiposIdCtrl = TextEditingController();
  bool _isDigipos = false;
  String? _selectedHariPjp;

  // 2. Identitas Pemilik & Pajak
  final _picCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _ktpCtrl = TextEditingController();
  final _npwpCtrl = TextEditingController();
  final _alamatNpwpCtrl = TextEditingController();
  bool _showTaxOptional = false;

  // 3. Wilayah Berjenjang, Alamat & Koordinat Map
  final _addressCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String _tapName = '-';
  List<RegionOption> _provinces = const [];
  List<RegionOption> _cities = const [];
  List<RegionOption> _districts = const [];

  RegionOption? _selectedProvince;
  RegionOption? _selectedCity;
  RegionOption? _selectedDistrict;

  bool _loadingProvinces = true;
  bool _loadingCities = false;
  bool _loadingDistricts = false;

  double? _latitude;
  double? _longitude;
  bool _fetchingGps = false;

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _nomorRsCtrl.dispose();
    _digiposIdCtrl.dispose();
    _picCtrl.dispose();
    _phoneCtrl.dispose();
    _ktpCtrl.dispose();
    _npwpCtrl.dispose();
    _alamatNpwpCtrl.dispose();
    _addressCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    final token = await SessionManager.getToken();
    if (!mounted) return;
    if (token == null) {
      _goLogin();
      return;
    }

    // Ambil daftar provinsi & coba ambil koordinat GPS secara paralel
    try {
      final provData = await ApiClient.fetchOutletProvinces(token: token);
      if (!mounted) return;
      setState(() {
        _tapName = provData.tapName;
        _provinces = provData.provinces;
        _loadingProvinces = false;
      });
    } on ApiFailure catch (err) {
      if (!mounted) return;
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (mounted) _goLogin();
        return;
      }
      setState(() => _loadingProvinces = false);
      _showSnack(err.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingProvinces = false);
    }

    // Auto-capture GPS awal secara silent
    _captureGps(silent: true);
  }

  Future<void> _onProvinceChanged(RegionOption? prov) async {
    setState(() {
      _selectedProvince = prov;
      _selectedCity = null;
      _selectedDistrict = null;
      _cities = const [];
      _districts = const [];
    });
    if (prov == null) return;

    final token = await SessionManager.getToken();
    if (!mounted || token == null) return;

    setState(() => _loadingCities = true);
    try {
      final list = await ApiClient.fetchOutletCities(
        token: token,
        provinsiId: prov.id,
      );
      if (!mounted) return;
      setState(() {
        _cities = list;
        _loadingCities = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingCities = false);
    }
  }

  Future<void> _onCityChanged(RegionOption? city) async {
    setState(() {
      _selectedCity = city;
      _selectedDistrict = null;
      _districts = const [];
    });
    if (city == null) return;

    final token = await SessionManager.getToken();
    if (!mounted || token == null) return;

    setState(() => _loadingDistricts = true);
    try {
      final list = await ApiClient.fetchOutletDistricts(
        token: token,
        kotaKabId: city.id,
      );
      if (!mounted) return;
      setState(() {
        _districts = list;
        _loadingDistricts = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingDistricts = false);
    }
  }

  Future<void> _captureGps({bool silent = false}) async {
    if (_fetchingGps) return;
    setState(() => _fetchingGps = true);

    final snap = await LocationService.captureCurrentLocation();
    if (!mounted) return;

    setState(() {
      _fetchingGps = false;
      if (snap.hasCoordinates) {
        _latitude = snap.latitude;
        _longitude = snap.longitude;
      }
    });

    if (!silent) {
      if (snap.hasCoordinates) {
        _showSnack('Lokasi GPS berhasil diambil.');
      } else {
        _showSnack(
          'GPS belum tersedia. Silakan atur titik lokasi lewat Peta.',
          isError: true,
        );
      }
    }
  }

  Future<void> _openMapPicker() async {
    final picked = await OsmLocationPickerSheet.show(
      context,
      initialLat: _latitude,
      initialLng: _longitude,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _latitude = picked.latitude;
      _longitude = picked.longitude;
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) {
      _showSnack('Mohon lengkapi seluruh kolom yang wajib diisi.', isError: true);
      return;
    }

    if (_selectedProvince == null ||
        _selectedCity == null ||
        _selectedDistrict == null) {
      _showSnack('Provinsi, Kota/Kab, dan Kecamatan wajib dipilih.',
          isError: true);
      return;
    }

    if (_latitude == null || _longitude == null) {
      _showSnack('Titik lokasi outlet di peta wajib ditentukan.', isError: true);
      return;
    }

    final token = await SessionManager.getToken();
    if (!mounted) return;
    if (token == null) {
      _goLogin();
      return;
    }

    setState(() => _submitting = true);
    try {
      final res = await ApiClient.submitOutletRequest(
        token: token,
        payload: {
          'name': _nameCtrl.text.trim(),
          'nomor_rs': _nomorRsCtrl.text.trim(),
          'is_digipos': _isDigipos,
          'digipos_id': _isDigipos ? _digiposIdCtrl.text.trim() : '',
          'customer_pic': _picCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim(),
          'customer_ktp': _ktpCtrl.text.trim(),
          'npwp': _npwpCtrl.text.trim(),
          'alamat_npwp': _alamatNpwpCtrl.text.trim(),
          'hari_pjp': _selectedHariPjp ?? '',
          'provinsi_name': _selectedProvince!.name,
          'kota_name': _selectedCity!.name,
          'kecamatan_name': _selectedDistrict!.name,
          'address': _addressCtrl.text.trim(),
          'latitude': _latitude,
          'longitude': _longitude,
          'notes': _notesCtrl.text.trim(),
        },
      );
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack(res.message);
      Navigator.of(context).pop(true);
    } on ApiFailure catch (err) {
      if (!mounted) return;
      setState(() => _submitting = false);
      if (err.unauthorized) {
        await SessionManager.clearSession();
        if (mounted) _goLogin();
        return;
      }
      _showSnack(err.message, isError: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack('Gagal mengirim pengajuan: $e', isError: true);
    }
  }

  void _goLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          msg,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.5, color: WahanaColors.white),
        ),
        backgroundColor: isError ? WahanaColors.maroon : WahanaColors.success,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(20.0, 0.0, 20.0, 16.0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.0),
        ),
        duration: const Duration(milliseconds: 2400),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WahanaColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(14.0, 12.0, 14.0, 8.0),
              child: Row(
                children: [
                  NeuBox(
                    style: NeuStyle.raised,
                    radius: 14.0,
                    width: 42.0,
                    height: 42.0,
                    margin: EdgeInsets.zero,
                    interactive: true,
                    alignment: Alignment.center,
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      size: 20.0,
                      color: WahanaColors.ink,
                    ),
                  ),
                  const SizedBox(width: 10.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Ajukan Outlet Baru',
                          style: TextStyle(
                            fontSize: 17.0,
                            fontWeight: FontWeight.w700,
                            color: WahanaColors.ink,
                          ),
                        ),
                        Text(
                          'Wilayah TAP: $_tapName • Status awal Pending',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.2,
                            color: WahanaColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Form Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14.0, 4.0, 14.0, 24.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // SECTION 1: PROFIL TOKO
                      _sectionCard(
                        icon: Icons.storefront_rounded,
                        title: '1. Profil Toko',
                        children: [
                          _inputField(
                            controller: _nameCtrl,
                            label: 'Nama Toko / Outlet',
                            hint: 'Contoh: Berkah Cell',
                            required: true,
                          ),
                          const SizedBox(height: 12.0),
                          _inputField(
                            controller: _nomorRsCtrl,
                            label: 'Nomor RS / Chip Mkios Utama (Opsional)',
                            hint: '0812xxxxxxxx',
                            keyboardType: TextInputType.phone,
                          ),
                          const SizedBox(height: 12.0),

                          // Checkbox Outlet DigiPOS Telkomsel
                          Container(
                            padding: const EdgeInsets.all(11.0),
                            decoration: BoxDecoration(
                              color: _isDigipos
                                  ? WahanaColors.maroon.withValues(alpha: 0.06)
                                  : WahanaColors.bg,
                              borderRadius: BorderRadius.circular(14.0),
                              border: Border.all(
                                color: _isDigipos
                                    ? WahanaColors.maroon.withValues(alpha: 0.35)
                                    : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      _isDigipos = !_isDigipos;
                                      if (!_isDigipos) {
                                        _digiposIdCtrl.clear();
                                      }
                                    });
                                  },
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 24.0,
                                        height: 24.0,
                                        child: Checkbox(
                                          value: _isDigipos,
                                          activeColor: WahanaColors.maroon,
                                          onChanged: (v) {
                                            setState(() {
                                              _isDigipos = v == true;
                                              if (!_isDigipos) {
                                                _digiposIdCtrl.clear();
                                              }
                                            });
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 8.0),
                                      const Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Outlet DigiPOS Telkomsel',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: WahanaColors.ink,
                                              ),
                                            ),
                                            Text(
                                              'Centang jika outlet sudah memiliki akun DigiPOS',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                color:
                                                    WahanaColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_isDigipos) ...[
                                  const SizedBox(height: 10.0),
                                  _inputField(
                                    controller: _digiposIdCtrl,
                                    label: 'ID DigiPOS Toko',
                                    hint: 'Masukkan ID DigiPOS resmi',
                                    required: true,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 12.0),

                          // Pilihan Hari Kunjungan / PJP (Opsional)
                          const Row(
                            children: [
                              Text(
                                'Hari Kunjungan / PJP (Opsional)',
                                style: TextStyle(
                                  fontSize: 12.0,
                                  fontWeight: FontWeight.w700,
                                  color: WahanaColors.ink,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4.0),
                          const Text(
                            'Usulan hari kunjungan rutin untuk outlet ini (dapat disesuaikan PIC saat persetujuan).',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: WahanaColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8.0),
                          Wrap(
                            spacing: 6.0,
                            runSpacing: 6.0,
                            children: _pjpDays.map((day) {
                              final selected = _selectedHariPjp == day;
                              return InkWell(
                                borderRadius: BorderRadius.circular(10.0),
                                onTap: () {
                                  setState(() {
                                    _selectedHariPjp = selected ? null : day;
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11.0,
                                    vertical: 7.0,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? WahanaColors.maroon
                                        : WahanaColors.bg,
                                    borderRadius: BorderRadius.circular(10.0),
                                    border: Border.all(
                                      color: selected
                                          ? WahanaColors.maroon
                                          : const Color(0xFFCBD5E1),
                                    ),
                                  ),
                                  child: Text(
                                    day,
                                    style: TextStyle(
                                      fontSize: 11.0,
                                      fontWeight: FontWeight.w700,
                                      color: selected
                                          ? WahanaColors.white
                                          : WahanaColors.textPrimary,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),

                      const SizedBox(height: 14.0),

                      // SECTION 2: IDENTITAS PEMILIK & PAJAK
                      _sectionCard(
                        icon: Icons.person_outline_rounded,
                        title: '2. Identitas Pemilik & Kontak',
                        children: [
                          _inputField(
                            controller: _picCtrl,
                            label: 'Nama Pemilik (Sesuai KTP)',
                            hint: 'Nama pemilik toko sesuai KTP',
                            required: true,
                          ),
                          const SizedBox(height: 12.0),
                          _inputField(
                            controller: _phoneCtrl,
                            label: 'No. HP / WhatsApp',
                            hint: '08xxxxxxxxxx',
                            keyboardType: TextInputType.phone,
                            required: true,
                          ),
                          const SizedBox(height: 8.0),
                          InkWell(
                            onTap: () => setState(
                                () => _showTaxOptional = !_showTaxOptional),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4.0),
                              child: Row(
                                children: [
                                  Icon(
                                    _showTaxOptional
                                        ? Icons.expand_less_rounded
                                        : Icons.expand_more_rounded,
                                    size: 18.0,
                                    color: WahanaColors.maroon,
                                  ),
                                  const SizedBox(width: 4.0),
                                  const Text(
                                    'Data KTP & NPWP (Opsional)',
                                    style: TextStyle(
                                      fontSize: 12.0,
                                      fontWeight: FontWeight.w700,
                                      color: WahanaColors.maroon,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_showTaxOptional) ...[
                            const SizedBox(height: 8.0),
                            _inputField(
                              controller: _ktpCtrl,
                              label: 'Nomor KTP Pemilik (Opsional)',
                              hint: '16 digit NIK',
                              keyboardType: TextInputType.number,
                            ),
                            const SizedBox(height: 10.0),
                            _inputField(
                              controller: _npwpCtrl,
                              label: 'Nomor NPWP (Opsional)',
                              hint: 'Nomor NPWP toko / pemilik',
                            ),
                            const SizedBox(height: 10.0),
                            _inputField(
                              controller: _alamatNpwpCtrl,
                              label: 'Alamat Sesuai NPWP (Opsional)',
                              hint: 'Alamat yang tertera di NPWP',
                              maxLines: 2,
                            ),
                          ],
                        ],
                      ),

                      const SizedBox(height: 14.0),

                      // SECTION 3: WILAYAH, ALAMAT & LOKASI PETA
                      _sectionCard(
                        icon: Icons.map_outlined,
                        title: '3. Wilayah, Alamat & Lokasi Peta',
                        children: [
                          _regionDropdown(
                            label: 'Provinsi',
                            hint: _loadingProvinces
                                ? 'Memuat provinsi...'
                                : 'Pilih Provinsi',
                            value: _selectedProvince,
                            items: _provinces,
                            enabled: !_loadingProvinces,
                            onChanged: _onProvinceChanged,
                          ),
                          const SizedBox(height: 11.0),
                          _regionDropdown(
                            label: 'Kota / Kabupaten',
                            hint: _loadingCities
                                ? 'Memuat kota/kab...'
                                : (_selectedProvince == null
                                    ? 'Pilih provinsi terlebih dahulu'
                                    : 'Pilih Kota / Kabupaten'),
                            value: _selectedCity,
                            items: _cities,
                            enabled:
                                _selectedProvince != null && !_loadingCities,
                            onChanged: _onCityChanged,
                          ),
                          const SizedBox(height: 11.0),
                          _regionDropdown(
                            label: 'Kecamatan',
                            hint: _loadingDistricts
                                ? 'Memuat kecamatan...'
                                : (_selectedCity == null
                                    ? 'Pilih kota/kab terlebih dahulu'
                                    : 'Pilih Kecamatan'),
                            value: _selectedDistrict,
                            items: _districts,
                            enabled:
                                _selectedCity != null && !_loadingDistricts,
                            onChanged: (val) =>
                                setState(() => _selectedDistrict = val),
                          ),
                          const SizedBox(height: 12.0),
                          _inputField(
                            controller: _addressCtrl,
                            label: 'Alamat Lengkap Toko',
                            hint: 'Nama jalan, RT/RW, patokan toko',
                            maxLines: 3,
                            required: true,
                          ),
                          const SizedBox(height: 12.0),

                          // Titik Lokasi Peta (OpenStreetMap Gratis)
                          const Row(
                            children: [
                              Text(
                                'Titik Lokasi Peta (Lat, Lng)',
                                style: TextStyle(
                                  fontSize: 12.0,
                                  fontWeight: FontWeight.w700,
                                  color: WahanaColors.ink,
                                ),
                              ),
                              Text(
                                ' *',
                                style: TextStyle(
                                  fontSize: 12.0,
                                  fontWeight: FontWeight.w700,
                                  color: WahanaColors.maroon,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6.0),
                          Container(
                            padding: const EdgeInsets.all(12.0),
                            decoration: BoxDecoration(
                              color: (_latitude != null && _longitude != null)
                                  ? const Color(0xFFECFDF5)
                                  : const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(14.0),
                              border: Border.all(
                                color: (_latitude != null && _longitude != null)
                                    ? const Color(0xFFA7F3D0)
                                    : const Color(0xFFFDE68A),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      (_latitude != null && _longitude != null)
                                          ? Icons.check_circle_rounded
                                          : Icons.location_off_rounded,
                                      size: 18.0,
                                      color: (_latitude != null &&
                                              _longitude != null)
                                          ? const Color(0xFF059669)
                                          : const Color(0xFFD97706),
                                    ),
                                    const SizedBox(width: 8.0),
                                    Expanded(
                                      child: Text(
                                        (_latitude != null &&
                                                _longitude != null)
                                            ? '${_latitude!.toStringAsFixed(6)}, ${_longitude!.toStringAsFixed(6)}'
                                            : 'Titik lokasi belum dipilih',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: (_latitude != null &&
                                                  _longitude != null)
                                              ? const Color(0xFF065F46)
                                              : const Color(0xFF92400E),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10.0),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: WahanaColors.ink,
                                          side: const BorderSide(
                                              color: Color(0xFFCBD5E1)),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(11.0),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 9.0),
                                        ),
                                        onPressed: _fetchingGps
                                            ? null
                                            : () => _captureGps(),
                                        icon: _fetchingGps
                                            ? const SizedBox(
                                                width: 14.0,
                                                height: 14.0,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2.0,
                                                ),
                                              )
                                            : const Icon(
                                                Icons.my_location_rounded,
                                                size: 16.0,
                                              ),
                                        label: const Text(
                                          'GPS Saya',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8.0),
                                    Expanded(
                                      flex: 2,
                                      child: ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: WahanaColors.ink,
                                          foregroundColor: WahanaColors.white,
                                          elevation: 0,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(11.0),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 9.0),
                                        ),
                                        onPressed: _openMapPicker,
                                        icon: const Icon(Icons.map_rounded,
                                            size: 16.0),
                                        label: const Text(
                                          'Atur Lokasi di Peta',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 12.0),
                          _inputField(
                            controller: _notesCtrl,
                            label: 'Catatan Tambahan (Opsional)',
                            hint: 'Misal: Potensi penjualan bagus, dekat pasar',
                            maxLines: 2,
                          ),
                        ],
                      ),

                      const SizedBox(height: 18.0),

                      // Tombol Kirim Pengajuan
                      SizedBox(
                        height: 50.0,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: WahanaColors.maroon,
                            foregroundColor: WahanaColors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16.0),
                            ),
                          ),
                          onPressed: _submitting ? null : _submit,
                          icon: _submitting
                              ? const SizedBox(
                                  width: 18.0,
                                  height: 18.0,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: WahanaColors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded, size: 18.0),
                          label: Text(
                            _submitting
                                ? 'Mengirim Pengajuan...'
                                : 'Kirim Pengajuan Outlet Baru',
                            style: const TextStyle(
                              fontSize: 14.0,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return NeuBox(
      style: NeuStyle.raised,
      radius: 18.0,
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 17.0, color: WahanaColors.maroon),
              const SizedBox(width: 7.0),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: WahanaColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12.0),
          ...children,
        ],
      ),
    );
  }

  Widget _inputField({
    required TextEditingController controller,
    required String label,
    String? hint,
    bool required = false,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.8,
                fontWeight: FontWeight.w700,
                color: WahanaColors.ink,
              ),
            ),
            if (required)
              const Text(
                ' *',
                style: TextStyle(
                  fontSize: 11.8,
                  fontWeight: FontWeight.w700,
                  color: WahanaColors.maroon,
                ),
              ),
          ],
        ),
        const SizedBox(height: 5.0),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          validator: required
              ? (v) =>
                  (v == null || v.trim().isEmpty) ? '$label wajib diisi' : null
              : null,
          style: const TextStyle(
            fontSize: 13.0,
            fontWeight: FontWeight.w500,
            color: WahanaColors.ink,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 12.0,
              color: WahanaColors.textSecondary,
            ),
            filled: true,
            fillColor: WahanaColors.white,
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12.0, vertical: 11.0),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.0),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.0),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.0),
              borderSide:
                  const BorderSide(color: WahanaColors.maroon, width: 1.4),
            ),
          ),
        ),
      ],
    );
  }

  Widget _regionDropdown({
    required String label,
    required String hint,
    required RegionOption? value,
    required List<RegionOption> items,
    required bool enabled,
    required ValueChanged<RegionOption?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.8,
                fontWeight: FontWeight.w700,
                color: WahanaColors.ink,
              ),
            ),
            const Text(
              ' *',
              style: TextStyle(
                fontSize: 11.8,
                fontWeight: FontWeight.w700,
                color: WahanaColors.maroon,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5.0),
        DropdownButtonFormField<RegionOption>(
          value: value,
          isExpanded: true,
          decoration: InputDecoration(
            filled: true,
            fillColor: enabled ? WahanaColors.white : const Color(0xFFF1F5F9),
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.0),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.0),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
          ),
          hint: Text(
            hint,
            style: const TextStyle(
              fontSize: 12.0,
              color: WahanaColors.textSecondary,
            ),
          ),
          items: items
              .map(
                (opt) => DropdownMenuItem<RegionOption>(
                  value: opt,
                  child: Text(
                    opt.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: WahanaColors.ink,
                    ),
                  ),
                ),
              )
              .toList(),
          onChanged: enabled ? onChanged : null,
          validator: (v) => v == null ? '$label wajib dipilih' : null,
        ),
      ],
    );
  }
}
