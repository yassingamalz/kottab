import 'package:flutter/foundation.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/prior_knowledge.dart';
import 'package:kottab/providers/app_store.dart';

/// Today's plan, the 7-day projection and the algorithm settings.
class ScheduleProvider extends ChangeNotifier {
  ScheduleProvider(this._store) {
    _store.addListener(notifyListeners);
  }

  final AppStore _store;

  bool get isLoading => !_store.isLoaded;

  DailyPlan get todayPlan => _store.todayPlan;

  /// Index 0 is today.
  List<DailyPlan> get weekPlan => _store.weekPlan;

  DailyPlan? get tomorrowPlan =>
      _store.weekPlan.length > 1 ? _store.weekPlan[1] : null;

  AppSettings get settings => _store.settings;

  PriorKnowledge get priorKnowledge => _store.priorKnowledge;

  /// Surah to ask «هل تراجع ما تحفظه منها أولًا؟» about, if any.
  int? get pendingReachPrompt => _store.pendingReachPrompt;

  Future<void> answerReachPrompt(int surahId, {required bool repeatFirst}) =>
      _store.answerReachPrompt(surahId, repeatFirst: repeatFirst);

  int get dailyVerseTarget => _store.settings.dailyVerseTarget;
  int get realDailyVerses => _store.realDailyVerses(dailyVerseTarget);
  PaceUnit get paceUnit => _store.settings.paceUnit;
  int get rubPerDay => _store.settings.rubPerDay;
  Set<int> get memorizationDays => _store.settings.memorizationDays;
  int get reviewWindowVerses => _store.settings.reviewWindowVerses;
  int get reviewWindowRubs => _store.settings.reviewWindowRubs;
  int get oldReviewCycleDays => _store.settings.oldReviewCycleDays;

  Future<void> setDailyVerseTarget(int value) =>
      _store.updateSettings((s) => s.copyWith(dailyVerseTarget: value));

  Future<void> setPaceUnit(PaceUnit unit) =>
      _store.updateSettings((s) => s.copyWith(paceUnit: unit));

  Future<void> setRubPerDay(int value) =>
      _store.updateSettings((s) => s.copyWith(rubPerDay: value));

  Future<void> setMemorizationDays(Set<int> days) =>
      _store.updateSettings((s) => s.copyWith(memorizationDays: days));

  Future<void> setReviewWindowVerses(int value) =>
      _store.updateSettings((s) => s.copyWith(reviewWindowVerses: value));

  Future<void> setReviewWindowRubs(int value) =>
      _store.updateSettings((s) => s.copyWith(reviewWindowRubs: value));

  Future<void> setOldReviewCycleDays(int value) =>
      _store.updateSettings((s) => s.copyWith(oldReviewCycleDays: value));

  /// Recomputes the plan if the calendar day changed since the last build.
  Future<void> refresh() => _store.refreshIfDayChanged();

  @override
  void dispose() {
    _store.removeListener(notifyListeners);
    super.dispose();
  }
}
