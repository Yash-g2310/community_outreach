import 'package:erick_connect_app/utils/ride_display.dart';
import 'package:erick_connect_app/services/error_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  test('ride statuses and cancellation codes are readable', () {
    expect(rideStatusLabel('cancelled_by_driver'), 'Cancelled by driver');
    expect(rideStatusLabel('ride_cancelled_by_driver'), 'Cancelled by driver');
    expect(rideStatusLabel('started'), 'Ride in progress');
    expect(rideStatusLabel('unknown_backend_status'), 'Status unavailable');
    expect(
      rideCancellationReason('no_driver_accepted'),
      'No driver accepted the request.',
    );
    expect(rideCancellationReason('some_new_code'), isNull);
    expect(
      rideCancellationReason('The rider changed plans'),
      'The rider changed plans',
    );
  });

  testWidgets('ride dates are localized and invalid dates are safe', (
    tester,
  ) async {
    late String formatted;
    late String invalid;
    final localDate = DateTime.parse('2025-01-02T12:30:00Z').toLocal();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            formatted = formatRideDateTime(context, '2025-01-02T12:30:00Z');
            invalid = formatRideDateTime(context, 'invalid');
            final l10n = MaterialLocalizations.of(context);
            expect(formatted, contains(l10n.formatMediumDate(localDate)));
            expect(
              formatted,
              contains(
                l10n.formatTimeOfDay(
                  TimeOfDay.fromDateTime(localDate),
                  alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(
                    context,
                  ),
                ),
              ),
            );
            return const SizedBox();
          },
        ),
      ),
    );
    expect(formatted, isNot(contains('T12:30:00Z')));
    expect(invalid, 'Not available');
  });

  test('technical errors do not appear in user messages', () {
    final service = ErrorService();
    expect(
      service.getErrorMessage(Exception('technical detail 123')),
      'An unexpected error occurred. Please try again.',
    );
    expect(
      service.getErrorMessage(
        null,
        response: http.Response('{"error":"internal_code"}', 400),
      ),
      'Invalid request. Please check your input.',
    );
  });
}
