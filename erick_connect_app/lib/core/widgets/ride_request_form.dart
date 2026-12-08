import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class RideRequestForm extends StatelessWidget {
  final TextEditingController pickupController;
  final TextEditingController dropController;
  final TextEditingController passengerController;
  final VoidCallback onSubmit;
  final bool isLoading;
  final bool enabled;

  const RideRequestForm({
    super.key,
    required this.pickupController,
    required this.dropController,
    required this.passengerController,
    required this.onSubmit,
    this.isLoading = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final canEdit = enabled && !isLoading;
    InputDecoration fieldDecoration(String label, IconData icon, Color color) {
      return InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: color, size: 22),
        filled: true,
        fillColor: const Color(0xFFF5F6F8),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF20252D), width: 1.5),
        ),
      );
    }

    return Column(
      children: [
        TextField(
          controller: pickupController,
          enabled: canEdit,
          textInputAction: TextInputAction.next,
          decoration: fieldDecoration(
            'Pickup location',
            Icons.my_location_rounded,
            const Color(0xFF27A777),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: dropController,
          enabled: canEdit,
          textInputAction: TextInputAction.next,
          decoration: fieldDecoration(
            'Where are you going?',
            Icons.location_on_rounded,
            const Color(0xFF20252D),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: passengerController,
          enabled: canEdit,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: fieldDecoration(
            'Number of passengers',
            Icons.people_outline_rounded,
            const Color(0xFF69727D),
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton(
            onPressed: canEdit ? onSubmit : null,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF20252D),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Find an E-Rickshaw',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
          ),
        ),
      ],
    );
  }
}
