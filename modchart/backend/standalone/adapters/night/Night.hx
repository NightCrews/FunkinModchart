package modchart.backend.standalone.adapters.night;

import funkin.play.PlayState;

/**
 * NightEngine adapter entry point (instantiated via `FM_ENGINE=NIGHT`).
 * Splash lane/player resolution lives in BaseNight; here we only hide the
 * engine's own splash groups so FM renders splashes itself.
 */
class Night extends BaseNight {
	override public function onModchartingDispose() {
		super.onModchartingDispose();
	}

	override public function onModchartingInitialization() {
		super.onModchartingInitialization();

		final ps = PlayState.instance;
		if (ps == null)
			return;
		if (ps.grpNoteSplashes != null)
			ps.grpNoteSplashes.visible = false;
		if (ps.grpHoldSplashes != null)
			ps.grpHoldSplashes.visible = false;
	}
}
