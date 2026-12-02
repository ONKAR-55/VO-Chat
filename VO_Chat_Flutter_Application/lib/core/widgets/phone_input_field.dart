import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';

class CountryDialCode {
  final String isoCode;
  final String dialCode;
  final String name;
  final String flagEmoji;

  const CountryDialCode({
    required this.isoCode,
    required this.dialCode,
    required this.name,
    required this.flagEmoji,
  });
}

class PhoneInputField extends StatefulWidget {
  final TextEditingController controller;
  final String? labelText;
  final String? hintText;
  final String? Function(String?)? validator;
  final bool enabled;
  final void Function(String fullE164)? onChanged;

  const PhoneInputField({
    super.key,
    required this.controller,
    this.labelText = 'Phone Number',
    this.hintText = '9876543210',
    this.validator,
    this.enabled = true,
    this.onChanged,
  });

  @override
  State<PhoneInputField> createState() => PhoneInputFieldState();
}

class PhoneInputFieldState extends State<PhoneInputField> {
  static const List<CountryDialCode> supportedCountries = [
    CountryDialCode(isoCode: 'IN', dialCode: '+91', name: 'India', flagEmoji: '🇮🇳'),
    CountryDialCode(isoCode: 'US', dialCode: '+1', name: 'United States', flagEmoji: '🇺🇸'),
    CountryDialCode(isoCode: 'GB', dialCode: '+44', name: 'United Kingdom', flagEmoji: '🇬🇧'),
    CountryDialCode(isoCode: 'AE', dialCode: '+971', name: 'United Arab Emirates', flagEmoji: '🇦🇪'),
    CountryDialCode(isoCode: 'CA', dialCode: '+1', name: 'Canada', flagEmoji: '🇨🇦'),
    CountryDialCode(isoCode: 'AU', dialCode: '+61', name: 'Australia', flagEmoji: '🇦🇺'),
    CountryDialCode(isoCode: 'DE', dialCode: '+49', name: 'Germany', flagEmoji: '🇩🇪'),
    CountryDialCode(isoCode: 'SG', dialCode: '+65', name: 'Singapore', flagEmoji: '🇸🇬'),
    CountryDialCode(isoCode: 'FR', dialCode: '+33', name: 'France', flagEmoji: '🇫🇷'),
    CountryDialCode(isoCode: 'JP', dialCode: '+81', name: 'Japan', flagEmoji: '🇯🇵'),
    CountryDialCode(isoCode: 'SA', dialCode: '+966', name: 'Saudi Arabia', flagEmoji: '🇸🇦'),
    CountryDialCode(isoCode: 'BR', dialCode: '+55', name: 'Brazil', flagEmoji: '🇧🇷'),
  ];

  late CountryDialCode _selectedCountry;
  CountryDialCode get selectedCountry => _selectedCountry;

  @override
  void initState() {
    super.initState();
    _selectedCountry = _detectDefaultCountry();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _notifyChanged();
    });
  }

  CountryDialCode _detectDefaultCountry() {
    try {
      final localeCountry = WidgetsBinding.instance.platformDispatcher.locale.countryCode?.toUpperCase();
      if (localeCountry != null) {
        final match = supportedCountries.where((c) => c.isoCode == localeCountry);
        if (match.isNotEmpty) return match.first;
      }
    } catch (_) {}
    return supportedCountries.first; // Defaults to India (+91)
  }

  void _showCountryPicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  'Select Country Dial Code',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: supportedCountries.length,
                  itemBuilder: (context, idx) {
                    final item = supportedCountries[idx];
                    return ListTile(
                      leading: Text(item.flagEmoji, style: const TextStyle(fontSize: 24)),
                      title: Text(item.name),
                      trailing: Text(
                        item.dialCode,
                        style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                      ),
                      onTap: () {
                        setState(() {
                          _selectedCountry = item;
                        });
                        Navigator.pop(ctx);
                        _notifyChanged();
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _notifyChanged() {
    if (widget.onChanged != null) {
      widget.onChanged!(getFullE164Phone());
    }
  }

  String getFullE164Phone() {
    final raw = widget.controller.text.trim().replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (raw.startsWith('+')) return raw;
    return '${_selectedCountry.dialCode}$raw';
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      enabled: widget.enabled,
      keyboardType: TextInputType.phone,
      onChanged: (_) => _notifyChanged(),
      validator: (val) {
        if (val == null || val.trim().isEmpty) {
          return 'Phone number is required';
        }
        final cleaned = val.trim().replaceAll(RegExp(r'[\s\-\(\)]'), '');
        if (cleaned.length < 7 || cleaned.length > 15) {
          return 'Enter a valid phone number (7-15 digits)';
        }
        if (widget.validator != null) {
          return widget.validator!(getFullE164Phone());
        }
        return null;
      },
      decoration: InputDecoration(
        labelText: widget.labelText,
        hintText: widget.hintText,
        prefixIcon: InkWell(
          onTap: widget.enabled ? _showCountryPicker : null,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_selectedCountry.flagEmoji, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 4),
                Text(
                  _selectedCountry.dialCode,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const Icon(Icons.arrow_drop_down, size: 20, color: AppColors.lightTextSecondary),
              ],
            ),
          ),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
      ),
    );
  }
}
