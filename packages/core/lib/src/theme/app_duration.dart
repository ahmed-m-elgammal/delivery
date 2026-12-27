/// Durations (AGENTS.md rule 2): no widget hardcodes a Duration.
abstract final class AppDuration {
  static const Duration short = Duration(milliseconds: 150);
  static const Duration medium = Duration(milliseconds: 300);
  static const Duration long = Duration(milliseconds: 500);

  /// Flash guard matches the 400ms splash fade; the static art reads as a
  /// transition, not a loading wait.
  static const Duration splash = Duration(milliseconds: 400);

  /// The deadline on a backend read. PostgREST has no timeout of its own and
  /// retries three times, so a stalled read never returns and a screen that
  /// awaited it sits on the launch mark. One number, used by every client.
  static const Duration backendRequest = Duration(seconds: 8);

  /// How long a screen waits for optional metadata before it paints what it
  /// already has. Bounded on purpose: a screen's main content never sits
  /// behind a request it can live without, and the optional part either makes
  /// this window or is dropped rather than inserted under a reader.
  static const Duration optionalRead = Duration(milliseconds: 400);

  /// How long the shop page waits for the reads it can draw without: the
  /// vendor's type list and its opening hours. They go out together with the
  /// menu, so this caps what a stalled one adds rather than what the page
  /// waits for in the ordinary case, and it sits below [backendRequest] so a
  /// read that never answers cannot be the reason a page takes the client's
  /// whole deadline. Above a cold round trip on a phone, so a merely slow link
  /// still shows the categories and the week.
  static const Duration pageExtrasRead = Duration(seconds: 5);

  /// How long a sign-in waits for the browser round trip.
  static const Duration signInWait = Duration(minutes: 2);

  /// How long the app waits for the auth server to say whether a provider is
  /// switched on, before it opens the provider's page without that answer.
  ///
  /// One settings read on the tap, before any page opens: a few hundred bytes
  /// and one round trip. It is bounded so that a phone with no usable network
  /// opens the page it would have opened anyway instead of leaving the tap
  /// waiting: the check exists to refuse a switched-off provider, never a
  /// sign-in, so a slow answer must not become the reason nothing happens.
  static const Duration providerCheck = Duration(seconds: 4);

  /// How long the Android account picker has to be on screen before a cancel
  /// can be the user changing their mind.
  ///
  /// A misconfigured Android client comes back from Google as a cancellation
  /// in a few milliseconds, before any picker could have been drawn, and a
  /// cancellation is the one sign-in outcome the login screen stays quiet
  /// about. Anything that fast is treated as a failure so the screen and the
  /// device log say so (docs/google-sign-in.md).
  static const Duration googlePickerCancelFloor = Duration(seconds: 1);

  /// How long a GPS fix may take before the screen offers the text fields
  /// alone (technical guard, not a business value).
  static const Duration locationFixWait = Duration(seconds: 20);

  /// How often the rider app asks the device for a position before the server
  /// has named a cadence (0176 answers the interval the setting holds). A
  /// technical guard, not a business value: the setting is the cadence, and
  /// this only covers the first round trip failing, or a device with no fix
  /// yet, so the loop never has to guess a number of its own.
  static const Duration riderLocationProbe = Duration(seconds: 30);

  /// How long the customer's tracking screen waits for Realtime to confirm its
  /// subscription before it carries on with the read it already has.
  ///
  /// The socket joining is not the backend listening: a change written in
  /// between is delivered to nobody, so the screen reads once more when this
  /// returns. The bound keeps a dead socket from holding the screen, which
  /// already has its first read on display by then.
  static const Duration liveConfirm = Duration(seconds: 5);

  /// A duration in whole seconds, for a number the server sent (the rider's
  /// location interval, 0176) rather than a token. Not a value: the caller's
  /// number is the value, and this only keeps `Duration(seconds:)` out of a
  /// file that has no business naming a duration.
  static Duration seconds(int value) => Duration(seconds: value);

  /// How often a list that has no push re-reads the backend (the rider's
  /// deliveries): how soon a new assignment shows up.
  static const Duration listRefresh = Duration(seconds: 30);

  /// How often the map picker's draw probe samples the map's own pixels while
  /// it waits for the first tile (technical guard, not a business value: it is
  /// the probe's cost per second, and the probe is capped by sample count).
  static const Duration mapProbe = Duration(milliseconds: 180);

  /// The longest the spinner over an undrawn map can stay once a fetch is
  /// outstanding: a phone with no usable network ends with a spinner that went
  /// away, not one that stays for the session. The spinner itself appears only
  /// when a request has gone out and no bytes have come back, which needs no
  /// timing constant of its own.
  ///
  /// Twenty seconds, so that it can only ever be the no-bytes-at-all case and
  /// never the exit for a map that is still loading. It clears on the FIRST
  /// arrival, so the number it has to stay clear of is the first arrival, which
  /// has been 1875 to 5283 ms across the runs that recorded one: this is about
  /// four times the slowest. It is also twice the worst last arrival this lane
  /// has recorded on an unthrottled link, 10.3 s, which is the spread the
  /// reviewer sized it against.
  static const Duration mapIndicatorBound = Duration(seconds: 20);

  /// How long one connection step in the bench's open probe may take. A probe,
  /// not app behaviour: a socket that has not answered in twenty seconds has
  /// not answered, and the run says so rather than hanging the scenario.
  static const Duration mapNetTimeout = Duration(seconds: 20);

  /// How long the picker waits for the archive to open before it says so.
  ///
  /// The open is one range request, and it is not one number. On this emulator
  /// the same call has measured 578 and 661 ms at full speed and 728 ms first
  /// thing on a fresh boot; behind a 500 ms delay, 2731 and 2779 ms, 3512 ms
  /// first thing on a fresh boot, and 2764 ms in a process that opened it
  /// mid-boot. The spread is the connection and the boot, not the archive: on
  /// the delayed run the map appears 11 ms after the archive opens.
  ///
  /// Fifteen seconds is four times the slowest of those, so it can only ever be
  /// a request that is not coming back rather than a slow one still working,
  /// and it is deliberately shorter than the spinner's twenty-second backstop:
  /// the screen ends on a notice that says something, not on a spinner that
  /// vanishes.
  static const Duration mapOpenBound = Duration(seconds: 15);

  /// How long a rider's statement stays fresh enough to show again without a
  /// new read. Entering the money tab re-reads only past this window, so
  /// flicking between the two tabs is not a round trip per tap, while a figure
  /// that could have moved refreshes the moment the tab is opened.
  static const Duration moneyFresh = Duration(seconds: 60);

  /// How long one read of such a list may take before it counts as failed.
  /// Shorter than [listRefresh], so a hung connection reaches the stale path
  /// before the next poll.
  static const Duration listReadTimeout = Duration(seconds: 10);

  /// How long the home waits for the order cards before it stops reserving
  /// their space and draws without them. One round trip on a screen that is
  /// already usable, so it is bounded rather than given the session: a hung
  /// read must not leave the hero reserved forever.
  static const Duration homeExtrasRead = Duration(seconds: 8);

  /// How long a downloaded image stays on disk before it counts as a miss and
  /// is fetched again (the image disk cache TTL).
  static const Duration imageCacheTtl = Duration(days: 14);

  /// How long a refused rider request waits before it may be asked again. The
  /// server keeps the same window (0181, rider_request_cooldown) and refuses
  /// anything sooner: this copy only lets the screen say so before the tap
  /// instead of after it.
  static const Duration riderRequestCooldown = Duration(hours: 24);

  /// How long the address form waits for the geocoder before it leaves the
  /// street line to the customer: the last rung of one ladder.
  ///
  /// The geocode worker bounds each upstream at 1800 ms and may ask two, so its
  /// own worst case is 3.6 s; the function waits 4500 ms for the worker
  /// (`WORKER_TIMEOUT_MS` in supabase/functions/reverse-geocode/geocode.ts).
  /// This is longer than both, so a slow answer fails at the worker, where it
  /// is logged, rather than on the phone. All three rungs used to be 4000 ms,
  /// which cut a two-upstream miss off here and again in the function before
  /// the worker could finish.
  ///
  /// The form does not sit on this wait either way: the point is saved first
  /// and the street line fills when the answer lands.
  static const Duration geocodeWait = Duration(seconds: 5);
}
