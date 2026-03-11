import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:notes/helper/theme_provider.dart';
import 'package:provider/provider.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontFamily: 'Quicksand',
          ),
        ),
        centerTitle: true,
      ),
      body: ListView(
        children: [
          _buildSectionHeader(context, 'Appearance'),
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: const Text('Dark Mode'),
            trailing: Switch(
              value: Provider.of<ThemeProvider>(context).isDarkMode,
              onChanged: (value) {
                Provider.of<ThemeProvider>(
                  context,
                  listen: false,
                ).toggleTheme();
              },
            ),
          ),
          const Divider(),
          _buildSectionHeader(context, 'Language'),
          ListTile(
            leading: const Icon(Icons.language_rounded),
            title: const Text('App Language'),
            subtitle: Text(
              FlutterLocalization.instance.currentLocale?.languageCode == 'en'
                  ? 'English'
                  : 'Français',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              _showLanguagePicker(context);
            },
          ),
          const Divider(),
          _buildSectionHeader(context, 'About'),
          const ListTile(
            leading: Icon(Icons.info_outline_rounded),
            title: Text('Version'),
            trailing: Text('0.3.0'),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).primaryColor,
          fontWeight: FontWeight.bold,
          fontSize: 13,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  void _showLanguagePicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 20),
          ListTile(
            title: const Text('English'),
            leading: Radio<String>(
              value: 'en',
              groupValue:
                  FlutterLocalization.instance.currentLocale?.languageCode,
              onChanged: (val) {
                FlutterLocalization.instance.translate('en');
                Navigator.pop(context);
              },
            ),
            onTap: () {
              FlutterLocalization.instance.translate('en');
              Navigator.pop(context);
            },
          ),
          ListTile(
            title: const Text('Français'),
            leading: Radio<String>(
              value: 'fr',
              groupValue:
                  FlutterLocalization.instance.currentLocale?.languageCode,
              onChanged: (val) {
                FlutterLocalization.instance.translate('fr');
                Navigator.pop(context);
              },
            ),
            onTap: () {
              FlutterLocalization.instance.translate('fr');
              Navigator.pop(context);
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
