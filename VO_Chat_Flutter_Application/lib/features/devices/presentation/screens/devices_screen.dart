import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/widgets/vo_loading_indicator.dart';
import '../../../../core/widgets/vo_scaffold.dart';
import '../../data/devices_repository.dart';
import '../../domain/models/device_info.dart';

class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key});

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  late final DevicesRepository _devicesRepository;
  bool _isLoading = true;
  List<DeviceInfo> _devices = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _devicesRepository = sl<DevicesRepository>();
    _loadDevices();
  }

  Future<void> _loadDevices() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final list = await _devicesRepository.getDevices();
      setState(() {
        _devices = list;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _confirmRevoke(DeviceInfo device) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Revoke Device'),
        content: Text(
          'Are you sure you want to revoke access for "${device.name}"? '
          'This will terminate its active session immediately.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.alertRed),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Revoke Access', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _devicesRepository.revokeDevice(device.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Device "${device.name}" revoked')),
          );
          _loadDevices();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to revoke device: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget content;
    if (_isLoading) {
      content = const VoLoadingIndicator(message: 'Loading active devices...');
    } else if (_error != null) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 48, color: AppColors.alertRed),
              const SizedBox(height: 12),
              Text('Unable to load devices', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(_error!, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadDevices,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    } else if (_devices.isEmpty) {
      content = const Center(child: Text('No active devices registered'));
    } else {
      content = RefreshIndicator(
        onRefresh: _loadDevices,
        child: ListView.separated(
          padding: const EdgeInsets.all(16.0),
          itemCount: _devices.length,
          separatorBuilder: (context, index) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final device = _devices[index];
            final icon = device.platform.toLowerCase() == 'ios'
                ? Icons.phone_iphone
                : device.platform.toLowerCase() == 'android'
                    ? Icons.phone_android
                    : Icons.devices;

            return Card(
              child: ListTile(
                leading: Icon(icon, color: AppColors.primary),
                title: Row(
                  children: [
                    Expanded(child: Text(device.name, style: theme.textTheme.titleMedium)),
                    if (device.isCurrentDevice)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.secureGreen.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'THIS DEVICE',
                          style: TextStyle(
                            color: AppColors.secureGreen,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                subtitle: Text(
                  'Platform: ${device.platform} • Status: ${device.isActive ? 'Active' : 'Revoked'}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.lightTextSecondary,
                  ),
                ),
                trailing: !device.isCurrentDevice && device.isActive
                    ? IconButton(
                        icon: const Icon(Icons.delete_outline, color: AppColors.alertRed),
                        tooltip: 'Revoke Device',
                        onPressed: () => _confirmRevoke(device),
                      )
                    : null,
              ),
            );
          },
        ),
      );
    }

    return VoScaffold(
      appBar: AppBar(
        title: const Text('Linked Devices'),
      ),
      body: content,
    );
  }
}
