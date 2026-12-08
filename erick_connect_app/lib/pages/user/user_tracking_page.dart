import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cancellable_tile_provider/flutter_map_cancellable_tile_provider.dart';
import 'package:latlong2/latlong.dart';

import '../../config/api_endpoints.dart';
import '../../core/controllers/ride_location_publisher.dart';
import '../../core/mixins/safe_state_mixin.dart';
import '../../models/ride_id.dart';
import '../../utils/ride_display.dart';
import '../../router/app_router.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import '../../services/error_service.dart';
import '../../services/logger_service.dart';
import '../../services/websocket_service.dart';
import 'user_page.dart';

/// Rider's active-ride screen backed solely by FastAPI snapshots and events.
class UserTrackingPage extends StatefulWidget {
  const UserTrackingPage({super.key, required this.rideId});

  final RideId rideId;

  @override
  State<UserTrackingPage> createState() => _UserTrackingPageState();
}

class _UserTrackingPageState extends State<UserTrackingPage>
    with SafeStateMixin {
  final ApiService _apiService = ApiService();
  final AuthService _authService = AuthService();
  final WebSocketService _webSocketService = WebSocketService();
  final ErrorService _errorService = ErrorService();
  final RideLocationPublisher _locationPublisher = RideLocationPublisher(
    role: 'rider',
  );

  StreamSubscription? _subscription;
  StreamSubscription<void>? _reconnectSubscription;
  StreamSubscription<WebSocketConnectionStatus>? _connectionSubscription;
  LatLng? _riderLocation;
  LatLng? _driverLocation;
  String _status = 'accepted';
  int _stateVersion = 0;
  int _driverLocationSequence = 0;
  bool _isLoading = true;
  bool _isCancelling = false;
  bool _terminalHandled = false;
  late WebSocketConnectionStatus _connectionStatus;

  @override
  void initState() {
    super.initState();
    _connectionStatus = _webSocketService.passengerConnectionStatus;
    _subscription = _webSocketService.passengerMessages.listen(_handleEvent);
    _reconnectSubscription = _webSocketService.passengerReconnected.listen((_) {
      unawaited(_resyncAfterReconnect());
    });
    _connectionSubscription = _webSocketService.passengerConnectionStates
        .listen((status) {
          if (mounted) safeSetState(() => _connectionStatus = status);
        });
    _initialize();
  }

  Future<void> _initialize() async {
    final authState = await _authService.getAuthState();
    if (!authState.isAuthenticated) return;
    try {
      await _webSocketService.connectPassenger(jwtToken: authState.accessToken);
    } catch (error) {
      Logger.warning(
        'Passenger WebSocket is unavailable; waiting for automatic recovery: $error',
        tag: 'UserTracking',
      );
    }
    await _refreshSnapshot();
    if (!_isTerminal(_status)) {
      await _locationPublisher.start(
        rideId: widget.rideId,
        onLocation: (location) => safeSetState(() => _riderLocation = location),
      );
    }
    safeSetState(() => _isLoading = false);
  }

  Future<void> _resyncAfterReconnect() async {
    if (!mounted) return;
    await _refreshSnapshot();
    if (!mounted || _isTerminal(_status)) return;
    _locationPublisher.republishLatest();
  }

  Future<void> _refreshSnapshot() async {
    try {
      final response = await _apiService.get(
        RideEndpoints.snapshot(widget.rideId),
      );
      if (response.statusCode == 200) {
        _applySnapshot(_decode(response.body));
      } else {
        _errorService.handleError(context, null, response: response);
      }
    } catch (error) {
      Logger.error(
        'Unable to load ride snapshot',
        error: error,
        tag: 'UserTracking',
      );
    }
  }

  Map<dynamic, dynamic> _decode(String body) {
    return Map<String, dynamic>.from(jsonDecode(body) as Map);
  }

  void _handleEvent(Map<String, dynamic> event) {
    if (!mounted || event['ride_id']?.toString() != widget.rideId) return;
    switch (event['type']?.toString()) {
      case 'ride_snapshot':
        _applySnapshot(event);
        break;
      case 'ride_location_updated':
        _applyPeerLocation(event);
        break;
      case 'ride_state_changed':
        _applyState(
          event['status']?.toString(),
          _asInt(event['state_version']),
          reason: event['reason']?.toString(),
        );
        break;
    }
  }

  void _applySnapshot(Map<dynamic, dynamic> snapshot) {
    _applyState(
      snapshot['status']?.toString(),
      _asInt(snapshot['state_version']),
    );
    final peer = snapshot['peer_location'];
    if (peer is Map) _applyPeerLocation(Map<String, dynamic>.from(peer));
  }

  void _applyPeerLocation(Map<dynamic, dynamic> location) {
    if (location['participant']?.toString() != 'driver') return;
    final sequence = _asInt(location['sequence']) ?? 0;
    if (sequence <= _driverLocationSequence) return;
    final latitude = _asDouble(location['latitude']);
    final longitude = _asDouble(location['longitude']);
    if (latitude == null || longitude == null) return;
    safeSetState(() {
      _driverLocationSequence = sequence;
      _driverLocation = LatLng(latitude, longitude);
    });
  }

  void _applyState(String? status, int? version, {String? reason}) {
    if (status == null || status.isEmpty) return;
    if (version != null && version < _stateVersion) return;
    safeSetState(() {
      _status = status;
      if (version != null) _stateVersion = version;
    });
    if (_isTerminal(status)) _handleTerminalState(reason);
  }

  Future<void> _handleTerminalState(String? reason) async {
    if (_terminalHandled || !mounted) return;
    _terminalHandled = true;
    await _locationPublisher.dispose();
    if (!mounted) return;
    final completed = _status == 'completed';
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(completed ? 'Ride Completed' : 'Ride Ended'),
        content: Text(
          rideCancellationReason(reason) ?? _terminalMessage(_status),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (mounted) AppRouter.pushReplacement(context, const UserMapScreen());
  }

  Future<void> _cancelRide() async {
    if (_isCancelling || _isTerminal(_status)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel ride?'),
        content: const Text(
          'This will end the current ride request for you and the driver.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep ride'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cancel', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    safeSetState(() => _isCancelling = true);
    try {
      final response = await _apiService.post(
        RideEndpoints.riderCancel(widget.rideId),
        body: {'reason': 'Cancelled by rider'},
      );
      if (response.statusCode == 200) {
        final data = _decode(response.body);
        _applyState(
          data['status']?.toString(),
          _asInt(data['state_version']),
          reason: 'Cancelled by rider',
        );
      } else if (mounted) {
        _errorService.handleError(context, null, response: response);
      }
    } catch (error) {
      if (mounted) _errorService.handleError(context, error);
    } finally {
      if (mounted) safeSetState(() => _isCancelling = false);
    }
  }

  int? _asInt(dynamic value) =>
      value is num ? value.toInt() : int.tryParse(value?.toString() ?? '');
  double? _asDouble(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '');
  bool _isTerminal(String status) => const {
    'completed',
    'cancelled_by_rider',
    'cancelled_by_driver',
    'expired',
  }.contains(status);

  String _terminalMessage(String status) {
    switch (status) {
      case 'completed':
        return 'The driver marked this ride as completed.';
      case 'cancelled_by_driver':
        return 'The driver cancelled this ride.';
      case 'cancelled_by_rider':
        return 'This ride was cancelled.';
      default:
        return 'The ride request expired.';
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _reconnectSubscription?.cancel();
    _connectionSubscription?.cancel();
    _locationPublisher.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final center = _riderLocation ?? _driverLocation;
    return PopScope(
      canPop: _isTerminal(_status),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Active Ride'),
          automaticallyImplyLeading: false,
        ),
        body: _isLoading || center == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  _statusPanel(),
                  Expanded(child: _map(center)),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _isCancelling || _isTerminal(_status)
                            ? null
                            : _cancelRide,
                        icon: const Icon(Icons.cancel, color: Colors.red),
                        label: Text(
                          _isCancelling ? 'Cancelling...' : 'Cancel ride',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _statusPanel() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    color: const Color(0xFFF1F3F5),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Status: ${rideStatusLabel(_status)}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(_connectionMessage()),
      ],
    ),
  );

  String _connectionMessage() {
    switch (_connectionStatus) {
      case WebSocketConnectionStatus.connected:
        return _driverLocation == null
            ? 'Connected. Waiting for the driver location.'
            : 'Driver location is live.';
      case WebSocketConnectionStatus.connecting:
        return 'Connecting to live tracking...';
      case WebSocketConnectionStatus.reconnecting:
        return 'Live connection interrupted. Reconnecting...';
      case WebSocketConnectionStatus.failed:
        return 'Live connection unavailable. Retrying in the background.';
      case WebSocketConnectionStatus.disconnected:
        return 'Live tracking is disconnected.';
    }
  }

  Widget _map(LatLng center) => FlutterMap(
    options: MapOptions(initialCenter: center, initialZoom: 15),
    children: [
      TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'com.erick.connect',
        tileProvider: kIsWeb
            ? CancellableNetworkTileProvider()
            : NetworkTileProvider(),
      ),
      MarkerLayer(
        markers: [
          if (_riderLocation != null)
            Marker(
              point: _riderLocation!,
              width: 48,
              height: 48,
              child: const Icon(
                Icons.person_pin_circle,
                color: Colors.green,
                size: 36,
              ),
            ),
          if (_driverLocation != null)
            Marker(
              point: _driverLocation!,
              width: 48,
              height: 48,
              child: const Icon(
                Icons.electric_rickshaw,
                color: Color(0xFF27A777),
                size: 36,
              ),
            ),
        ],
      ),
    ],
  );
}
