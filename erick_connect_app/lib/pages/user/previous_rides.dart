import 'package:flutter/material.dart';
import 'dart:convert';
import '../../config/api_endpoints.dart';
import '../../services/logger_service.dart';
import '../../services/error_service.dart';
import '../../services/api_service.dart';
import '../../router/app_router.dart';
import '../../utils/ride_display.dart';

class PreviousRidesPage extends StatefulWidget {
  final bool isDriver; // Required (Must be provided by caller)

  const PreviousRidesPage({super.key, required this.isDriver});

  @override
  State<PreviousRidesPage> createState() => _PreviousRidesPageState();
}

class _PreviousRidesPageState extends State<PreviousRidesPage> {
  List<Map<String, dynamic>> previousRides = [];
  bool isLoading = true;
  bool loadFailed = false;
  final ErrorService _errorService = ErrorService();
  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _fetchPreviousRides();
  }

  Future<void> _fetchPreviousRides() async {
    final endpoint = RideEndpoints.listHistory;
    setState(() {
      isLoading = true;
      loadFailed = false;
    });

    try {
      final res = await _apiService.get(endpoint);
      if (!mounted) return;

      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        setState(() {
          previousRides = List<Map<String, dynamic>>.from(data['rides'] ?? []);
          isLoading = false;
        });
      } else {
        final lastError = '${res.statusCode} ${res.body}';
        Logger.error(
          'PreviousRides: $endpoint -> $lastError',
          tag: 'PreviousRides',
        );
        setState(() {
          isLoading = false;
          loadFailed = true;
        });
        if (mounted) {
          _errorService.showError(
            context,
            'Could not load your ride history. Please try again.',
          );
        }
      }
    } catch (e) {
      Logger.error('PreviousRides: exception: $e', tag: 'PreviousRides');
      if (!mounted) return;
      setState(() {
        isLoading = false;
        loadFailed = true;
      });
      if (mounted) {
        _errorService.showError(
          context,
          'Could not load your ride history. Please try again.',
        );
      }
    }
  }

  void _showRideDetailsDialog(Map<String, dynamic> ride) {
    showDialog(
      context: context,
      builder: (context) {
        bool isCancelled = ride['cancelled_at'] != null;
        final reason = rideCancellationReason(ride['cancellation_reason']);

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Ride Details',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _infoRow('Pickup Address', ride['pickup_address']),
                _infoRow('Dropoff Address', ride['dropoff_address']),
                _infoRow('Status', rideStatusLabel(ride['status'])),
                _infoRow(
                  'Requested',
                  formatRideDateTime(context, ride['requested_at']),
                ),
                if (ride['accepted_at'] != null)
                  _infoRow(
                    'Accepted',
                    formatRideDateTime(context, ride['accepted_at']),
                  ),
                if (ride['arrived_at'] != null)
                  _infoRow(
                    'Arrived',
                    formatRideDateTime(context, ride['arrived_at']),
                  ),
                if (ride['started_at'] != null)
                  _infoRow(
                    'Started',
                    formatRideDateTime(context, ride['started_at']),
                  ),
                if (ride['completed_at'] != null)
                  _infoRow(
                    'Completed',
                    formatRideDateTime(context, ride['completed_at']),
                  ),
                if (isCancelled)
                  _infoRow(
                    'Cancelled',
                    formatRideDateTime(context, ride['cancelled_at']),
                  ),
                if (isCancelled && reason != null) _infoRow('Reason', reason),
                _infoRow('Passengers', ride['passenger_count']),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => AppRouter.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _infoRow(String title, dynamic value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: Text(
              '$title:',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(flex: 5, child: Text(value?.toString() ?? '-')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Previous Rides'),
        backgroundColor: Colors.teal,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : loadFailed
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load your ride history.'),
                  TextButton(
                    onPressed: _fetchPreviousRides,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            )
          : previousRides.isEmpty
          ? const Center(child: Text('No previous rides found'))
          : ListView.builder(
              itemCount: previousRides.length,
              itemBuilder: (context, index) {
                final ride = previousRides[index];
                return GestureDetector(
                  onTap: () => _showRideDetailsDialog(ride),
                  child: Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    elevation: 4,
                    child: ListTile(
                      leading: const Icon(Icons.local_taxi, color: Colors.teal),
                      title: Text(
                        'Pickup: ${ride['pickup_address'] ?? '-'}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${rideStatusLabel(ride['status'])}\n${formatRideDateTime(context, ride['requested_at'])}',
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 18,
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
