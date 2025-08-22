import 'package:flutter/material.dart';

class FolderCreationDialog extends StatefulWidget {
  @override
  _FolderCreationDialogState createState() => _FolderCreationDialogState();
}

class _FolderCreationDialogState extends State<FolderCreationDialog> {
  final _controller = TextEditingController();
  Color? selectedColor;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Add new folder'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _controller,
            decoration: InputDecoration(labelText: 'Folder name'),
            autofocus: true,
          ),
          SizedBox(height: 16),
          Text('Choose a color:'),
          SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final color in [
                Colors.red,
                Colors.blue,
                Colors.green,
                Colors.yellow,
                Colors.purple,
              ])
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      selectedColor = color;
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: Colors.white,
                    shape: CircleBorder(),
                  ),
                  child: selectedColor == color
                      ? Icon(Icons.check, color: Colors.white)
                      : null,
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          child: Text('Cancel'),
          onPressed: () => Navigator.of(context).pop(),
        ),
        TextButton(
          child: Text('Add'),
          onPressed: () {
            if (_controller.text.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Please enter a folder name')),
              );
              return;
            }
            if (selectedColor == null) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('Please select a color')));
              return;
            }
            Navigator.of(
              context,
            ).pop({'name': _controller.text, 'color': selectedColor});
          },
        ),
      ],
    );
  }
}
