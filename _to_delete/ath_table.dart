// ---------------------------------------------------------------------------
// Widget: tabla de atletas (tablet y computador)
// ---------------------------------------------------------------------------
const _colAthlete = 5;
const _colCountry = 3;
const _colClass = 2;
const _colScore = 2;
const _colStatus = 2;

class _AthleteTableHeader extends StatelessWidget {
  const _AthleteTableHeader();

  @override
  Widget build(BuildContext context) {
    Widget h(String t, int flex) => Expanded(
          flex: flex,
          child: Text(t.toUpperCase(),
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: AppColors.neutral4)),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      decoration: const BoxDecoration(
        color: AppColors.neutral9,
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
        border: Border(
          top: BorderSide(color: AppColors.neutral8),
          left: BorderSide(color: AppColors.neutral8),
          right: BorderSide(color: AppColors.neutral8),
        ),
      ),
      child: Row(children: [
        h('Deportista', _colAthlete),
        h('País', _colCountry),
        h('Clasificación', _colClass),
        h('Promedio', _colScore),
        h('Estado', _colStatus),
        const SizedBox(width: 28),
      ]),
    );
  }
}

class _AthleteTableRow extends StatelessWidget {
  final Athlete athlete;
  final bool last;
  const _AthleteTableRow({required this.athlete, required this.last});

  @override
  Widget build(BuildContext context) {
    final inactive = athlete.status == 'Inactivo';
    final radius = last ? const BorderRadius.vertical(bottom: Radius.circular(14)) : BorderRadius.zero;
    return Material(
      color: AppColors.white,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: () => Navigator.of(context).pushNamed('/athlete-profile', arguments: athlete),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border(
              left: const BorderSide(color: AppColors.neutral8),
              right: const BorderSide(color: AppColors.neutral8),
              top: const BorderSide(color: AppColors.neutral8),
              bottom: last ? const BorderSide(color: AppColors.neutral8) : BorderSide.none,
            ),
          ),
          child: Opacity(
            opacity: inactive ? 0.55 : 1,
            child: Row(children: [
              Expanded(
                flex: _colAthlete,
                child: Row(children: [
                  UserAvatar(
                    image: athlete.image,
                    name: athlete.name,
                    radius: 20,
                    fontSize: 13,
                    backgroundColor: AppColors.primary10,
                    foregroundColor: AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(athlete.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.black)),
                  ),
                ]),
              ),
              Expanded(
                flex: _colCountry,
                child: Text(athlete.nationality.isEmpty ? '—' : athlete.nationality,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              ),
              Expanded(
                flex: _colClass,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: athlete.classification.isEmpty
                      ? const Text('—', style: TextStyle(color: AppColors.neutral5))
                      : _ClassBadge(classification: athlete.classification),
                ),
              ),
              Expanded(
                flex: _colScore,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: athlete.avgScore > 0
                      ? _ScoreChip(score: athlete.avgScore)
                      : const Text('—', style: TextStyle(color: AppColors.neutral5)),
                ),
              ),
              Expanded(
                flex: _colStatus,
                child: Align(alignment: Alignment.centerLeft, child: _StatusChip(status: athlete.status)),
              ),
              const SizedBox(width: 28, child: Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.neutral5)),
            ]),
          ),
        ),
      ),
    );
  }
}
