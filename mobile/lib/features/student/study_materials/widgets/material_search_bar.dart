import 'package:flutter/material.dart';

class MaterialSearchBar extends StatelessWidget {
  const MaterialSearchBar({
    super.key,
    required this.onChanged,
    this.controller,
    this.query = '',
    this.onClear,
  });

  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final String query;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.search_rounded),
      hintText: 'Search study materials',
      suffixIcon: query.isNotEmpty
          ? IconButton(
              tooltip: 'Clear search',
              icon: const Icon(Icons.close_rounded),
              onPressed: onClear,
            )
          : null,
    ),
  );
}
