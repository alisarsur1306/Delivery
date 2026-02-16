import 'package:delivery_common/delivery_common.dart';
import 'package:flutter_esc_pos_network/flutter_esc_pos_network.dart';
import 'package:flutter_esc_pos_utils/flutter_esc_pos_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _keyPrinterIp = 'thermal_printer_ip';
const _keyPrinterPort = 'thermal_printer_port';
const _defaultPort = 9100;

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

  static Future<bool> printOrderReceipt(
    Order order,
    String restaurantName,
  ) async {
    final address = await getPrinterAddress();
    if (address == null) return false;
    final parts = address.split(':');
    final ip = parts[0];
    final port = parts.length > 1
        ? int.tryParse(parts[1]) ?? _defaultPort
        : _defaultPort;

    List<int> ticket;
    try {
      ticket = await _buildReceipt(order, restaurantName);
    } catch (_) {
      return false;
    }
    final printer = PrinterNetworkManager(ip, port: port);
    try {
      final result = await printer.connect();
      if (result != PosPrintResult.success) return false;
      final printResult = await printer.printTicket(ticket);
      await printer.disconnect();
      return printResult == PosPrintResult.success;
    } catch (_) {
      return false;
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
      bytes += generator.text('לקוח: ${order.customerName}');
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
            '${item.quantity}x ${item.menuItem?.name ?? ReceiptStrings.item}${mods.isNotEmpty ? ' ($mods)' : ''} @ ${item.priceSnapshot} ₪';
        bytes += generator.text(line);
      }
    }
    bytes += generator.text(
      '---',
      styles: const PosStyles(align: PosAlign.center),
    );
    bytes += generator.text(
      '${ReceiptStrings.total} ${order.total} ₪',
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
