import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/house.dart';
import '../widgets/perch_snack_bar.dart';
import 'formatters.dart';
import 'links.dart';

/// All external actions share the same friendly failure handling.
abstract final class HouseActions {
  static Future<void> openMaps(BuildContext context, House house) async {
    final resolved = resolveMapsUrl(house.mapsUrl, house.address);
    if (resolved.isEmpty) {
      showPerchSnackBar(
        context,
        'Add an address or map link to open this home on a map.',
        icon: Icons.map_outlined,
      );
      return;
    }
    final uri = Uri.tryParse(resolved);
    if (uri == null) {
      _failed(context, 'That map link doesn\'t look right.');
      return;
    }
    await _launch(context, uri, failure: 'No maps app could open that link.');
  }

  static Future<void> openListing(BuildContext context, House house) async {
    final link = house.listingUrl.trim();
    if (link.isEmpty) {
      showPerchSnackBar(
        context,
        'No listing link saved for this home yet.',
        icon: Icons.link_off_rounded,
      );
      return;
    }
    final uri = Uri.tryParse(normalizeWebUrl(link));
    if (uri == null) {
      _failed(context, 'That listing link doesn\'t look right.');
      return;
    }
    await _launch(context, uri, failure: 'No browser could open that listing.');
  }

  static Future<void> call(BuildContext context, House house) async {
    final phone = house.contactPhone.trim();
    if (!hasEnoughPhoneDigits(phone)) {
      showPerchSnackBar(
        context,
        'Add a phone number for your contact first.',
        icon: Icons.phone_outlined,
      );
      return;
    }
    await _launch(
      context,
      phoneUri(phone),
      failure: 'No phone app could start that call.',
    );
  }

  static Future<void> whatsapp(BuildContext context, House house) async {
    final phone = house.contactPhone.trim();
    if (!hasEnoughPhoneDigits(phone)) {
      showPerchSnackBar(
        context,
        'Add a phone number for your contact first.',
        icon: Icons.chat_outlined,
      );
      return;
    }
    final firstName = house.contactName.trim().split(RegExp(r'\s+')).first;
    final greeting = firstName.isEmpty ? 'Hi' : 'Hi $firstName';
    final shortPrice = formatPriceShort(house.price, house.currency);
    final pricePart = shortPrice.isEmpty ? '' : ' ($shortPrice)';
    final message =
        '$greeting, I\'m interested in ${house.displayTitle}$pricePart. '
        'Could we connect about this home?';
    await _launch(
      context,
      whatsappUri(phone, message: message),
      failure: 'Couldn\'t open WhatsApp for that number.',
    );
  }

  static Future<void> email(BuildContext context, House house) async {
    final email = house.contactEmail.trim();
    if (!isValidEmail(email)) {
      showPerchSnackBar(
        context,
        'Add an email address for your contact first.',
        icon: Icons.mail_outline_rounded,
      );
      return;
    }
    await _launch(
      context,
      emailUri(email),
      failure: 'No email app could start that message.',
    );
  }

  static Future<void> copyAddress(BuildContext context, String address) async {
    final text = address.trim();
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    showPerchSnackBar(context, 'Address copied.');
  }

  static Future<void> _launch(
    BuildContext context,
    Uri uri, {
    required String failure,
  }) async {
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) _failed(context, failure);
    } catch (_) {
      if (context.mounted) _failed(context, failure);
    }
  }

  static void _failed(BuildContext context, String message) {
    if (!context.mounted) return;
    showPerchSnackBar(
      context,
      message,
      icon: Icons.error_outline_rounded,
      iconColor: const Color(0xFFF3B18E),
    );
  }
}
