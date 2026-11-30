import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../quiz/progression.dart';
import '../quiz/question_bank.dart';

typedef Translate = String Function(String, String, String);

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({
    super.key,
    required this.progress,
    required this.t,
  });

  final Progression progress;
  final Translate t;

  @override
  Widget build(BuildContext context) {
    final stars = progress.totalStars;
    final complete = AgeGroup.values.any(
      (group) => progress.stars(group, levelCount) > 0,
    );
    return Scaffold(
      appBar: AppBar(title: Text(t('Achievements', 'उपलब्धियाँ', 'कामगिरी'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.star_rounded,
                color: Color(0xff986000),
                size: 36,
              ),
              title: Text(t('Total stars', 'कुल सितारे', 'एकूण तारे')),
              trailing: Text(
                '$stars',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _badge(
            Icons.flag_outlined,
            t('First clear', 'पहला स्तर पूरा', 'पहिली पातळी पूर्ण'),
            stars > 0,
          ),
          _badge(
            Icons.auto_awesome,
            t('Ten stars', 'दस सितारे', 'दहा तारे'),
            stars >= 10,
          ),
          _badge(
            Icons.emoji_events_outlined,
            t(
              'Complete an age group',
              'एक आयु समूह पूरा करें',
              'एक वयोगट पूर्ण करा',
            ),
            complete,
          ),
        ],
      ),
    );
  }

  Widget _badge(IconData icon, String label, bool unlocked) => Card(
    child: ListTile(
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(
        unlocked ? t('Unlocked', 'अनलॉक', 'उघडले') : t('Locked', 'लॉक', 'बंद'),
      ),
      trailing: Icon(
        unlocked ? Icons.check_circle_outline : Icons.lock_outline,
      ),
    ),
  );
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key, required this.t});
  final Translate t;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(t('Privacy Policy', 'गोपनीयता नीति', 'गोपनीयता धोरण')),
    ),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          t(
            'Khelkadam works offline and has no account, ads, or online tracking. Your child’s name, age, settings, game progress, and play history are stored on this device. The parent PIN is protected by device storage.',
            'खेलकदम ऑफ़लाइन चलता है। इसमें खाता, विज्ञापन या ऑनलाइन ट्रैकिंग नहीं है। बच्चे का नाम, उम्र, सेटिंग, प्रगति और खेल का इतिहास इसी डिवाइस पर रहते हैं। अभिभावक PIN डिवाइस के सुरक्षित संग्रह में रहता है।',
            'खेळकदम ऑफलाइन चालतो. यात खाते, जाहिराती किंवा ऑनलाइन ट्रॅकिंग नाही. मुलाचे नाव, वय, सेटिंग्ज, प्रगती आणि खेळाचा इतिहास या उपकरणावर राहतात. पालक PIN उपकरणाच्या सुरक्षित संचयनात राहतो.',
          ),
        ),
        const SizedBox(height: 16),
        Text(
          t(
            'Copying an invite puts only the invitation text and any configured download link on your clipboard. You decide where to paste it. The invite contains no profile or play data.',
            'निमंत्रण कॉपी करने पर केवल निमंत्रण और उपलब्ध डाउनलोड लिंक क्लिपबोर्ड पर जाते हैं। कहाँ पेस्ट करना है, यह आप तय करते हैं। निमंत्रण में प्रोफ़ाइल या खेल का डेटा नहीं होता।',
            'निमंत्रण कॉपी केल्यावर फक्त निमंत्रण आणि उपलब्ध डाउनलोड लिंक क्लिपबोर्डवर जातात. ते कुठे पेस्ट करायचे ते तुम्ही ठरवता. निमंत्रणात प्रोफाइल किंवा खेळाची माहिती नसते.',
          ),
        ),
      ],
    ),
  );
}

Future<void> showInvite(BuildContext context, Translate t) async {
  const configuredUrl = String.fromEnvironment('KHELKADAM_DOWNLOAD_URL');
  final parsed = Uri.tryParse(configuredUrl);
  final link =
      parsed != null && parsed.scheme == 'https' && parsed.host.isNotEmpty
      ? configuredUrl
      : '';
  final greeting = t(
    'Come play Khelkadam with me!',
    'मेरे साथ खेलकदम खेलो!',
    'माझ्यासोबत खेळकदम खेळा!',
  );
  final message = link.isEmpty
      ? greeting
      : '$greeting\n${t('Download the game', 'गेम डाउनलोड करें', 'खेळ डाउनलोड करा')}: $link';
  final copied = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(t('Share App', 'ऐप साझा करें', 'ॲप शेअर करा')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(message),
          if (link.isEmpty) ...[
            const SizedBox(height: 12),
            Text(
              t(
                'A download link is not available in this build.',
                'इस बिल्ड में डाउनलोड लिंक उपलब्ध नहीं है।',
                'या बिल्डमध्ये डाउनलोड लिंक उपलब्ध नाही.',
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(t('Close', 'बंद करें', 'बंद करा')),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(dialogContext, true),
          icon: const Icon(Icons.copy),
          label: Text(
            t('Copy Invite', 'निमंत्रण कॉपी करें', 'निमंत्रण कॉपी करा'),
          ),
        ),
      ],
    ),
  );
  if (copied != true || !context.mounted) return;
  await Clipboard.setData(ClipboardData(text: message));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          t('Invite copied', 'निमंत्रण कॉपी हुआ', 'निमंत्रण कॉपी झाले'),
        ),
      ),
    );
  }
}
