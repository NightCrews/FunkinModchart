package modchart.backend.standalone.adapters.night;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import funkin.backend.ClientPrefs;
import funkin.backend.Conductor;
import funkin.play.PlayState;
import funkin.play.notes.Note;
import funkin.play.notes.NoteSplash;
import funkin.play.notes.StrumNote as Strum;
import funkin.play.notes.SustainSplash;
import funkin.play.notes.Strumline;
import modchart.backend.standalone.IAdapter;

/**
 * Funkin-Modchart adapter for NightEngine (current API).
 *
 * Player addressing follows Funkin-Modchart convention:
 *   0 = opponent, 1 = player
 * which matches NightEngine's strumline numbering (opponent 0 / player 1)
 * and Psych's `mustPress` convention. Extra/GF strumlines are folded onto
 * their side by `isPlayer` (GF notes have no FM lane of their own).
 */
class BaseNight implements IAdapter {
	private var __fCrochet:Float = 0;

	public function new() {
		try {
			setupLuaFunctions();
		} catch (e) {
			trace('[FunkinModchart Night Adapter] Failed while adding lua functions: $e');
		}
	}

	public function onModchartingDispose() {}

	public function onModchartingInitialization() {
		__fCrochet = (Conductor.crochet + 8) / 4;
	}

	private function setupLuaFunctions() {
		#if LUA_ALLOWED
		// todo
		#end
	}

	public function isTapNote(sprite:FlxSprite) {
		return sprite is Note;
	}

	// Song related
	public function getSongPosition():Float {
		return Conductor.songPosition;
	}

	public function getCurrentBeat():Float {
		@:privateAccess
		return PlayState.instance.curDecBeat;
	}

	public function getCurrentCrochet():Float {
		return Conductor.crochet;
	}

	public function getBeatFromStep(step:Float)
		return step * .25;

	public function arrowHit(arrow:FlxSprite) {
		if (arrow is Note)
			return cast(arrow, Note).wasGoodHit;
		return false;
	}

	public function isHoldEnd(arrow:FlxSprite) {
		if (arrow is Note) {
			final castedNote = cast(arrow, Note);

			if (castedNote.nextNote != null)
				return !castedNote.nextNote.isSustainNote;
		}
		return false;
	}

	// FM player index: 0 = opponent, 1 = player.
	inline function playerIndex(isPlayer:Bool):Int
		return isPlayer ? 1 : 0;

	inline function playerIndexFromStrum(strum:Strum):Int
		return strum.parent != null ? playerIndex(strum.parent.isPlayer) : (strum.player == 1 ? 1 : 0);

	public function getLaneFromArrow(arrow:FlxSprite) {
		if (arrow is Note)
			return cast(arrow, Note).noteData;
		else if (arrow is Strum)
			return cast(arrow, Strum).noteData;
		else if (arrow is NoteSplash) {
			final splash:NoteSplash = cast arrow;
			return splash.babyArrow != null ? splash.babyArrow.noteData : 0;
		} else if (arrow is SustainSplash) {
			final splash:SustainSplash = cast arrow;
			return splash.parentStrum != null ? splash.parentStrum.noteData : splash.noteData;
		}

		return 0;
	}

	public function getPlayerFromArrow(arrow:FlxSprite) {
		if (arrow is Note) {
			final note:Note = cast arrow;
			return note.parentStrumline != null ? playerIndex(note.parentStrumline.isPlayer) : playerIndex(note.mustPress);
		}
		if (arrow is Strum)
			return playerIndexFromStrum(cast arrow);
		if (arrow is NoteSplash) {
			final splash:NoteSplash = cast arrow;
			return splash.babyArrow != null ? playerIndexFromStrum(splash.babyArrow) : 0;
		}
		if (arrow is SustainSplash) {
			final splash:SustainSplash = cast arrow;
			if (splash.parentStrum != null)
				return playerIndexFromStrum(splash.parentStrum);
			return splash.parentNote != null ? playerIndex(splash.parentNote.mustPress) : 0;
		}
		return 0;
	}

	public function getKeyCount(?player:Int = 0):Int {
		return 4;
	}

	public function getPlayerCount():Int {
		return 2;
	}

	public function getTimeFromArrow(arrow:FlxSprite) {
		if (arrow is Note)
			return cast(arrow, Note).strumTime;

		return 0;
	}

	public function getHoldSubdivisions(hold:FlxSprite):Int {
		return 4;
	}

	public function getHoldLength(item:FlxSprite):Float
		return __fCrochet;

	public function getHoldParentTime(arrow:FlxSprite) {
		final note:Note = cast arrow;
		return note.parent != null ? note.parent.strumTime : note.strumTime;
	}

	public function getDownscroll():Bool {
		return ClientPrefs.data.downScroll;
	}

	function getStrumFromInfo(lane:Int, player:Int) {
		final group:Strumline = player == 0 ? PlayState.instance.opponentStrums : PlayState.instance.playerStrums;
		if (group == null)
			return null;

		for (strum in group.members) {
			if (strum != null && strum.noteData == lane)
				return strum;
		}
		return null;
	}

	public function getDefaultReceptorX(lane:Int, player:Int):Float {
		final strum = getStrumFromInfo(lane, player);
		return strum != null ? strum.x : 0;
	}

	public function getDefaultReceptorY(lane:Int, player:Int):Float {
		final strum = getStrumFromInfo(lane, player);
		if (strum == null)
			return 0;
		return getDownscroll() ? FlxG.height - strum.y - Note.swagWidth : strum.y;
	}

	public function getArrowCamera():Array<FlxCamera>
		return [PlayState.instance.camHUD];

	public function getCurrentScrollSpeed():Float {
		return PlayState.instance.songSpeed * .45;
	}

	// 0 receptors
	// 1 tap arrows
	// 2 hold arrows
	// 3 splashes
	static var __diagCalls:Int = 0;

	public function getArrowItems() {
		final pspr:Array<Array<Array<FlxSprite>>> = [[[], [], [], []], [[], [], [], []]];
		final ps = PlayState.instance;
		if (ps == null)
			return pspr;

		if (__diagCalls < 3) {
			var noteInfo:String = '';
			var found:Int = 0;
			ps.notes.forEachAlive(n -> {
				found++;
				if (noteInfo.length < 600)
					noteInfo += ' [t=${Std.int(n.strumTime)} d=${n.noteData} pl=${getPlayerFromArrow(n)} sus=${n.isSustainNote} fr=${n.frame != null ? Std.int(n.frame.frame.width) + "x" + Std.int(n.frame.frame.height) + " uv=" + Std.int(n.frame.uv.left * 1000) + "," + Std.int(n.frame.uv.top * 1000) + "," + Std.int(n.frame.uv.right * 1000) + "," + Std.int(n.frame.uv.bottom * 1000) : "null"} g=${n.graphic != null ? n.graphic.width + "x" + n.graphic.height : "null"} sc=${n.scale.x} x=${Std.int(n.x)} y=${Std.int(n.y)}]';
			});
			if (found > 0) {
				__diagCalls++;
				funkin.backend.system.Logs.watchdog('[FMNightDiag] call=$__diagCalls alive=$found songPos=${Std.int(getSongPosition())} beat=${getCurrentBeat()} speed=${getCurrentScrollSpeed()} downscroll=${getDownscroll()} notes:$noteInfo');
			}
		}

		if (ps.strumLines != null) {
			for (sl in ps.strumLines.members) {
				if (sl == null || !sl.visible)
					continue;
				// Girlfriend strums have no FM lane; skip them so they don't
				// overwrite the opponent receptors (same guard as the NV modchart).
				if (!sl.isPlayer && sl.strumID != 0)
					continue;

				final idx:Int = playerIndex(sl.isPlayer);
				for (strum in sl.members) {
					if (strum != null)
						pspr[idx][0].push(strum);
				}
			}
		}

		if (ps.notes != null) {
			ps.notes.forEachAlive(note -> {
				final player:Int = getPlayerFromArrow(note);
				pspr[player][note.isSustainNote ? 2 : 1].push(note);
			});
		}

		if (ps.grpNoteSplashes != null) {
			ps.grpNoteSplashes.forEachAlive(splash -> {
				if (splash.babyArrow != null && splash.active)
					pspr[playerIndexFromStrum(splash.babyArrow)][3].push(splash);
			});
		}

		if (ps.grpHoldSplashes != null) {
			ps.grpHoldSplashes.forEachAlive(splash -> {
				if (splash.active)
					pspr[getPlayerFromArrow(splash)][3].push(splash);
			});
		}

		return pspr;
	}
}
