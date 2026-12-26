// Desktop-only "Allow this device to pair?" dialog for the confirm-pairing
// flow (release/1.1.3). Shown on the HOST when a web/device hits
// POST /pair/request. The user's Allow click is the security gate — a
// malicious cross-origin / DNS-rebound page can only make this dialog appear;
// without an Allow tap nothing is paired and no bearer is minted.

import 'package:flutter/material.dart';

import '../services/pairing_requests.dart';
import '../services/pyre_server.dart';

Future<void> showPairRequestDialog(
    BuildContext context, PendingPairRequest req) async {
  await showDialog<void>(
    context: context,
    // Explicit choice required — a stray tap outside must not auto-resolve.
    barrierDismissible: false,
    builder: (ctx) {
      return AlertDialog(
        title: const Text('¿Permitir la vinculación de este dispositivo?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
                'Un dispositivo quiere vincularse a esta PC y leer y escribir tu biblioteca en la red local.'),
            const SizedBox(height: 14),
            Text('Desde:  ${req.requesterLabel}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            if (req.deviceName.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Nombre:  ${req.deviceName.trim()}'),
              ),
            const SizedBox(height: 14),
            Text(
              'Permítelo solo si acabas de abrir Pyre en un navegador. Si no lo esperabas, pulsa Denegar.',
              style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              PyreServer.instance.denyPairRequest(req.requestId);
              Navigator.of(ctx).pop();
            },
            child: const Text('Denegar'),
          ),
          TextButton(
            onPressed: () async {
              final nav = Navigator.of(ctx);
              await PyreServer.instance.approvePairRequest(req.requestId);
              nav.pop();
            },
            style: TextButton.styleFrom(
                foregroundColor: Theme.of(ctx).colorScheme.primary),
            child: const Text('Permitir'),
          ),
        ],
      );
    },
  );
}
