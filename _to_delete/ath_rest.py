p="modules/coach/views/athletes_screen.dart"
helpers = """
  // ── Búsqueda y cambio de vista (compartidos por ambos encabezados) ──────
  Widget _searchField() {
    return """+field.strip()+""";
  }

  Widget _viewToggle() {
    return """+toggle.strip()+""";
  }

  /// Encabezado según el ancho: en tablet y computador, título con resumen
  /// a la derecha y búsqueda, filtros y vista en una sola fila.
  Widget _buildToolbar() => LayoutBuilder(
        builder: (context, c) => c.maxWidth >= 760 ? _toolbarWide() : _toolbarNarrow(),
      );

  Widget _toolbarWide() {
    final members = context.watch<TeamProvider>().members;
    final active = members.where((m) => m.statusLabel == 'Activo').length;
    final byClass = <String, int>{};
    for (final m in members) {
      final c = (m.category ?? '').trim();
      if (c.isNotEmpty) byClass[c] = (byClass[c] ?? 0) + 1;
    }
    final classes = byClass.keys.toList()..sort();
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_selectedTeam,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.black)),
                    if (_selectedSubtitle.isNotEmpty)
                      Text(_selectedSubtitle, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              _summaryTile(Icons.groups_rounded, '${members.length}', 'Deportistas', AppColors.primary),
              const SizedBox(width: 10),
              _summaryTile(Icons.check_circle_outline_rounded, '$active', 'Activos', AppColors.success),
              const SizedBox(width: 10),
              _summaryTile(Icons.pause_circle_outline_rounded, '${members.length - active}', 'Inactivos', AppColors.neutral5),
              for (final c in classes.take(4)) ...[
                const SizedBox(width: 10),
                _summaryTile(Icons.emoji_events_outlined, '${byClass[c]}', c, AppColors.accent6),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              SizedBox(width: 360, child: _searchField()),
              const SizedBox(width: 16),
              Expanded(
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  _filterChip(null, 'Todos'),
                  _filterChip('Activo', 'Activos'),
                  _filterChip('Inactivo', 'Inactivos'),
                ]),
              ),
              const SizedBox(width: 12),
              _viewToggle(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryTile(IconData icon, String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color, height: 1.1)),
          Text(label, style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
        ]),
      ]),
    );
  }

"""
rep(p, [
("""  Widget _buildToolbar() {
    final totalMembers""", helpers+"""  Widget _toolbarNarrow() {
    final totalMembers"""),
("""  Widget _buildCardsView() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomPadding),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(""",
"""  Widget _buildCardsView() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return LayoutBuilder(builder: (context, c) {
      // Tablet y computador: tantas columnas como quepan (tarjetas de ~230 px).
      if (c.maxWidth >= 600) {
        return GridView.builder(
          padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomPadding),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 240,
            mainAxisExtent: 214,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
          ),
          itemCount: _filtered.length,
          itemBuilder: (_, i) => _AthleteCard(athlete: _filtered[i]),
        );
      }
      return _cardsMobile(bottomPadding);
    });
  }

  Widget _cardsMobile(double bottomPadding) {
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomPadding),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount("""),
("""  Widget _buildTableView() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return ListView.separated(""",
"""  Widget _buildTableView() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 840) return _listMobile(bottomPadding);
      // Tablet y computador: tabla con columnas.
      final list = _filtered;
      return ListView.builder(
        padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomPadding),
        itemCount: list.length + 1,
        itemBuilder: (_, i) => i == 0 ? const _AthleteTableHeader() : _AthleteTableRow(athlete: list[i - 1], last: i == list.length),
      );
    });
  }

  Widget _listMobile(double bottomPadding) {
    return ListView.separated("""),
("""        child: ResponsiveUtils.constrainedContainer(
          child: Column(
            children: [
              _buildToolbar(),""", """        child: ResponsiveUtils.constrainedContainer(
          maxWidth: 1440,
          child: Column(
            children: [
              _buildToolbar(),"""),
])
s=open(p).read()
table = open('../_to_delete/ath_table.dart').read()
marker="// ---------------------------------------------------------------------------\n// Widget: mini avatares apilados"
assert s.count(marker)==1
s=s.replace(marker, table.lstrip("\n")+"\n"+marker)
open(p,"w").write(s)
