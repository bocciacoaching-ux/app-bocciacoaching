import 'package:get/get.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/services/feed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/feed.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/feed_widgets.dart';
import '../../../core/theme/app_dimens.dart';

/// Buscar personas (atletas, entrenadores, clubes) para seguir.
class PeopleScreen extends StatefulWidget {
  const PeopleScreen({super.key});

  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen> {
  final _svc = FeedService.instance;
  final _query = TextEditingController();
  Timer? _debounce;
  List<FeedPerson>? _results;
  String? _error;
  int _req = 0;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _search);
  }

  Future<void> _search() async {
    final id = ++_req;
    final q = _query.text.trim();
    setState(() => _results = null);
    final r = await _svc.people(query: q.length >= 2 ? q : null);
    if (!mounted || id != _req) return;
    setState(() {
      _error = r.ok ? null : r.error;
      _results = r.data ?? [];
    });
  }

  @override
  Widget build(BuildContext context) {
    final searching = _query.text.trim().length >= 2;
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text('people.buscarPersonas'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodyLg)),
        centerTitle: true,
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s8),
          child: TextField(
            controller: _query,
            autofocus: true,
            onChanged: _onChanged,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              hintText: 'people.nombreAtletaEntrenadorClub'.tr,
              prefixIcon: const Icon(Symbols.search_rounded),
              isDense: true,
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.xl), borderSide: BorderSide.none),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s4, AppSpace.s20, AppSpace.s4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(searching ? 'RESULTADOS' : 'search.sugerenciasParaTi'.tr,
                style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, letterSpacing: .6, color: AppColors.textSecondary)),
          ),
        ),
        Expanded(
          child: _results == null
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(child: Text(_error!, textAlign: TextAlign.center))
                  : _results!.isEmpty
                      ? Center(
                          child: Text(searching ? 'search.noEncontramosNadieCon'.tr : 'people.sinSugerenciasPorAhora'.tr,
                              style: TextStyle(color: AppColors.textSecondary)),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s4, AppSpace.s16, AppSpace.s24),
                          itemCount: _results!.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) => FeedPersonTile(
                            _results![i],
                            onChanged: (u) => setState(() => _results![i] = u),
                          ),
                        ),
        ),
      ]),
    );
  }
}
