import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_scaffold.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
class AthleteSelectionScreen extends StatefulWidget {
  final String evaluationType;

  const AthleteSelectionScreen({
    super.key,
    required this.evaluationType,
  });

  @override
  State<AthleteSelectionScreen> createState() => _AthleteSelectionScreenState();
}

class _AthleteSelectionScreenState extends State<AthleteSelectionScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<String> selectedAthletes = [];

  // Simulación de atletas disponibles
  final List<Map<String, String>> allAthletes = [
    {'name': 'Juan Pérez', 'team': 'Equipo A'},
    {'name': 'María García', 'team': 'Equipo A'},
    {'name': 'Carlos López', 'team': 'Equipo B'},
    {'name': 'Ana Martínez', 'team': 'Equipo B'},
    {'name': 'David Rodríguez', 'team': 'Equipo C'},
    {'name': 'Elena Sánchez', 'team': 'Equipo C'},
    {'name': 'Roberto Díaz', 'team': 'Equipo A'},
    {'name': 'Lucia Fernández', 'team': 'Equipo B'},
  ];

  List<Map<String, String>> filteredAthletes = [];

  @override
  void initState() {
    super.initState();
    filteredAthletes = allAthletes;
    _searchController.addListener(_filterAthletes);
  }

  void _filterAthletes() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        filteredAthletes = allAthletes;
      } else {
        filteredAthletes = allAthletes
            .where((athlete) =>
                athlete['name']!.toLowerCase().startsWith(query))
            .toList();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _startTest() {
    if (selectedAthletes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('Por favor selecciona al menos un atleta', type: NoticeType.error),
      );
      return;
    }

    // Navegar a la pantalla de prueba
    Navigator.of(context).pushNamed(
      '/strength-test',
      arguments: {
        'evaluationType': widget.evaluationType,
        'athletes': selectedAthletes,
      },
    );
  }

  String _getEvaluationTitle() {
    return widget.evaluationType == 'strength'
        ? 'Prueba de control de fuerza'
        : 'Prueba de control de dirección';
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      appBar: AppBar(
        title: Text(_getEvaluationTitle()),
        backgroundColor: AppColors.primaryFill,
        foregroundColor: AppColors.white,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
        children: [
          // Header
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.all(AppSpace.s20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Elige la/o(s) atletas que harán la prueba',
                  style: TextStyle(
                    fontSize: AppType.titleSm,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textStrong,
                  ),
                ),
                const SizedBox(height: AppSpace.s12),
                Text(
                  'Escribe las primeras 3 letras del nombre del atleta y selecciónalo.',
                  style: TextStyle(
                    fontSize: AppType.body,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpace.s16),
                // Search field
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Buscar atleta...',
                    hintStyle: TextStyle(color: AppColors.textSecondary),
                    prefixIcon: Icon(Icons.search, color: AppColors.iconMuted),
                    filled: true,
                    fillColor: AppColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppColors.primary,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Athletes list
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s16 + MediaQuery.of(context).padding.bottom),
              itemCount: filteredAthletes.length,
              itemBuilder: (context, index) {
                final athlete = filteredAthletes[index];
                final isSelected = selectedAthletes.contains(athlete['name']);

                return Container(
                  margin: const EdgeInsets.only(bottom: AppSpace.s12),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.infoBg : AppColors.surface,
                    border: Border.all(
                      color: isSelected ? AppColors.primary : AppColors.surfaceVariant,
                      width: isSelected ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.s16,
                      vertical: AppSpace.s12,
                    ),
                    leading: Semantics(
                      checked: isSelected,
                      label: 'Seleccionar ${athlete['name']}',
                      child: GestureDetector(
                      onTap: () {
                        setState(() {
                          if (isSelected) {
                            selectedAthletes.remove(athlete['name']);
                          } else {
                            selectedAthletes.add(athlete['name']!);
                          }
                        });
                      },
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: isSelected ? AppColors.primaryFill : AppColors.surface,
                          border: Border.all(
                            color: AppColors.primary,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: isSelected
                            ? const Icon(
                                Icons.check,
                                color: AppColors.white,
                                size: 14,
                              )
                            : null,
                      ),
                    ),
                    ),
                    title: Text(
                      athlete['name']!,
                      style: TextStyle(
                        fontSize: AppType.bodyLg,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? AppColors.primary : AppColors.textStrong,
                      ),
                    ),
                    subtitle: Text(
                      athlete['team']!,
                      style: TextStyle(
                        fontSize: AppType.bodySm,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    onTap: () {
                      setState(() {
                        if (isSelected) {
                          selectedAthletes.remove(athlete['name']);
                        } else {
                          selectedAthletes.add(athlete['name']!);
                        }
                      });
                    },
                  ),
                );
              },
            ),
          ),
          // Start button
          Padding(
            padding: const EdgeInsets.all(AppSpace.s20),
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _startTest,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryFill,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Comenzar Prueba',
                  style: TextStyle(
                    fontSize: AppType.bodyLg,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onColor,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
