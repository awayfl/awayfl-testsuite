package {
    import flash.display.Loader;
    import flash.display.MovieClip;
    import flash.display.Sprite;
    import flash.events.Event;
    import flash.utils.ByteArray;

    // Intermediate_SpriteSheetAnimation reads LoaderInfo.loader after loadBytes.
    public class Stage3DLoaderInfoLoaderTest extends Sprite {
        [Embed(source="digits.swf", mimeType="application/octet-stream")]
        private var Digits:Class;

        private var loader:Loader = new Loader();

        public function Stage3DLoaderInfoLoaderTest() {
            trace("before loader=" + (loader.contentLoaderInfo.loader == loader ? "loader" : (loader.contentLoaderInfo.loader == null ? "null" : "other")));
            loader.contentLoaderInfo.addEventListener(Event.COMPLETE, onComplete);
            loader.loadBytes(new Digits() as ByteArray);
        }

        private function onComplete(e:Event):void {
            var li:Loader = null;
            try { li = e.currentTarget.loader; } catch (err:Error) { trace("loader error=" + err.errorID); }
            trace("after loader=" + (li == loader ? "loader" : (li == null ? "null" : "other")));
            trace("content is MovieClip=" + (e.currentTarget.content is MovieClip));
            try {
                var mc:MovieClip = MovieClip(e.currentTarget.content);
                trace("digits=" + (mc["digits"] != null));
            } catch (err2:Error) { trace("content error=" + err2.errorID); }
            trace("DONE");
        }
    }
}
