import 'package:delivery_common/delivery_common.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_esc_pos_network/flutter_esc_pos_network.dart';
import 'package:flutter_esc_pos_utils/flutter_esc_pos_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _keyPrinterIp = 'thermal_printer_ip';
const _keyPrinterPort = 'thermal_printer_port';
const _defaultPort = 9100;

/// Specific failure categories returned by [ThermalPrinterService.printOrderReceipt].
enum PrintFailureType {
  connectionRefused,
  timeout,
  paperOut,
  unknown,
}

/// Result of a print operation.
sealed class PrintResult {
  const PrintResult();
}

/// The receipt was sent to the printer successfully.
final class PrintSuccess extends PrintResult {
  const PrintSuccess();
}

/// The print operation failed with a specific reason.
final class PrintFailure extends PrintResult {
  const PrintFailure(this.type);
  final PrintFailureType type;
}

class ThermalPrinterService {
  static Future<String?> getPrinterAddress() async {
    final prefs = await SharedPreferences.getInstance();
    final ip = prefs.getString(_keyPrinterIp);
    if (ip == null || ip.isEmpty) return null;
    final port = prefs.getInt(_keyPrinterPort) ?? _defaultPort;
    return '$ip:$port';
  }

  static Future<void> setPrinter(String ip, int port) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPrinterIp, ip);
    await prefs.setInt(_keyPrinterPort, port);
  }

  /// Sends a simple test page to verify printer connectivity.
  static Future<bool> printTestPage() async {
    final address = await getPrinterAddress();
    if (address == null) return false;
    final parts = address.split(':');
    final ip = parts[0];
    final port = parts.length > 1
        ? int.tryParse(parts[1]) ?? _defaultPort
        : _defaultPort;

    final profile = await CapabilityProfile.load();
    final generator = Generator(PaperSize.mm80, profile);
    List<int> bytes = [];
    bytes += generator.text(
      'TEST',
      styles: const PosStyles(align: PosAlign.center, height: PosTextSize.size2, width: PosTextSize.size2),
    );
    bytes += generator.text(
      'Printer OK',
      styles: const PosStyles(align: PosAlign.center),
    );
    bytes += generator.feed(2);
    bytes += generator.cut();

    final printer = PrinterNetworkManager(ip, port: port);
    try {
      final result = await printer.connect();
      if (result != PosPrintResult.success) return false;
      final printResult = await printer.printTicket(bytes);
      await printer.disconnect();
      return printResult == PosPrintResult.success;
    } catch (e) {
      debugPrint('ThermalPrinterService printTestPage error: $e');
      return false;
    }
  }

  /// Prints a receipt for [order] and returns a [PrintResult] describing success
  /// or the specific failure type (connection refused, timeout, paper out, unknown).
  static Future<PrintResult> printOrderReceipt(
    Order order,
    String restaurantName,
  ) async {
    final address = await getPrinterAddress();
    if (address == null) {
      return const PrintFailure(PrintFailureType.connectionRefused);
    }
    final parts = address.split(':');
    final ip = parts[0];
    final port = parts.length > 1
        ? int.tryParse(parts[1]) ?? _defaultPort
        : _defaultPort;

    List<int> ticket;
    try {
      ticket = await _buildReceipt(order, restaurantName);
    } catch (e) {
      debugPrint('ThermalPrinterService _buildReceipt error: $e');
      return const PrintFailure(PrintFailureType.unknown);
    }

    final printer = PrinterNetworkManager(ip, port: port);
    try {
      final connectResult = await printer.connect().timeout(
        const Duration(seconds: 5),
        onTimeout: () => PosPrintResult.timeout,
      );
      if (connectResult == PosPrintResult.timeout) {
        debugPrint('ThermalPrinterService: connection timed out');
        return const PrintFailure(PrintFailureType.timeout);
      }
      if (connectResult != PosPrintResult.success) {
        debugPrint('ThermalPrinterService: connection refused ($connectResult)');
        return const PrintFailure(PrintFailureType.connectionRefused);
      }
      final printResult = await printer.printTicket(ticket);
      await printer.disconnect();
      if (printResult == PosPrintResult.success) {
        return const PrintSuccess();
      }
      // Map known PosPrintResult values to failure types.
      if (printResult == PosPrintResult.timeout) {
        return const PrintFailure(PrintFailureType.timeout);
      }
      // PosPrintResult.paperEmpty is the paper-out sentinel when available.
      final resultStr = printResult.toString().toLowerCase();
      if (resultStr.contains('paper') || resultStr.contains('empty')) {
        return const PrintFailure(PrintFailureType.paperOut);
      }
      return const PrintFailure(PrintFailureType.unknown);
    } catch (e) {
      debugPrint('ThermalPrinterService print connect/print error: $e');
      final msg = e.toString().toLowerCase();
      if (msg.contains('timeout') || msg.contains('timed out')) {
        return const PrintFailure(PrintFailureType.timeout);
      }
      if (msg.contains('refused') || msg.contains('connection')) {
        return const PrintFailure(PrintFailureType.connectionRefused);
      }
      if (msg.contains('paper') || msg.contains('empty')) {
        return const PrintFailure(PrintFailureType.paperOut);
      }
      return const PrintFailure(PrintFailureType.unknown);
    }
  }

  static Future<List<int>> _buildReceipt(
    Order order,
    String restaurantName,
  ) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(PaperSize.mm80, profile);
    List<int> bytes = [];
    bytes += generator.text(
      restaurantName,
      styles: const PosStyles(
        align: PosAlign.center,
        height: PosTextSize.size2,
        width: PosTextSize.size2,
      ),
    );
    bytes += generator.text(
      '---',
      styles: const PosStyles(align: PosAlign.center),
    );
    bytes += generator.text(
      '${ReceiptStrings.orderLabel}${order.displayNumber.replaceFirst('#', '')}',
      styles: const PosStyles(align: PosAlign.center),
    );
    bytes += generator.text(
      '${orderStatusLabel(order.status)} · ${order.createdAt?.toIso8601String().substring(0, 16) ?? "N/A"}',
      styles: const PosStyles(align: PosAlign.center),
    );
    bytes += generator.text(
      '---',
      styles: const PosStyles(align: PosAlign.center),
    );
    if ((order.customerName ?? '').isNotEmpty) {
      bytes += generator.text('${ReceiptStrings.customer}: ${order.customerName}');
    }
    bytes += generator.text(
      '${ReceiptStrings.delivery} ${order.deliveryAddress}',
    );
    if (order.deliveryNotes != null && order.deliveryNotes!.isNotEmpty) {
      bytes += generator.text('${ReceiptStrings.notes} ${order.deliveryNotes}');
    }
    bytes += generator.text(
      '---',
      styles: const PosStyles(align: PosAlign.center),
    );
    if (order.items != null) {
      for (final item in order.items!) {
        final mods = formatOrderItemModifiersForDisplay(item.modifiers);
        final line =
            '${item.quantity}x ${item.menuItem?.name ?? ReceiptStrings.item}${mods.isNotEmpty ? ' ($mods)' : ''} @ ${formatPrice(item.priceSnapshot)}';
        bytes += generator.text(line);
      }
    }
    bytes += generator.text(
      '---',
      styles: const PosStyles(align: PosAlign.center),
    );
    bytes += generator.text(
      '${ReceiptStrings.total} ${formatPrice(order.total)}',
      styles: const PosStyles(
        align: PosAlign.center,
        height: PosTextSize.size2,
      ),
    );
    bytes += generator.feed(2);
    bytes += generator.cut();
    return bytes;
  }
}
