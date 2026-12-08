import 'package:flutter/material.dart';

/// Widget for driver status controls (Online/Offline toggle)
class DriverStatusControls extends StatelessWidget {
  final bool isActive;
  final bool isLoading;
  final VoidCallback onGoOnline;
  final VoidCallback onGoOffline;

  const DriverStatusControls({
    super.key,
    required this.isActive,
    required this.isLoading,
    required this.onGoOnline,
    required this.onGoOffline,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F3F5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.circle,
                color: isActive ? const Color(0xFF27A777) : Colors.grey,
                size: 16,
              ),
              const SizedBox(width: 8),
              Text(
                isActive ? 'Online - Available for rides' : 'Offline',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF20252D),
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isLoading ? null : onGoOnline,
                  icon: Icon(
                    Icons.circle,
                    color: isActive ? const Color(0xFF27A777) : null,
                    size: 18,
                  ),
                  label: Text(isLoading ? 'Updating...' : 'Go Online'),
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isLoading ? null : onGoOffline,
                  icon: Icon(
                    Icons.circle,
                    color: !isActive ? Colors.grey : null,
                    size: 18,
                  ),
                  label: Text(isLoading ? 'Updating...' : 'Go Offline'),
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
