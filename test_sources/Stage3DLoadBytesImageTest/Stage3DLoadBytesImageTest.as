package {
    import flash.display.Bitmap;
    import flash.display.Loader;
    import flash.display.Sprite;
    import flash.events.Event;
    import flash.events.IOErrorEvent;
    import flash.utils.ByteArray;

    // Intermediate_MonsterHeadShading loads JPG bytes with Loader.loadBytes.
    public class Stage3DLoadBytesImageTest extends Sprite {
        [Embed(source="snow_positive_x.jpg", mimeType="application/octet-stream")]
        private var Jpg:Class;

        private var loader:Loader = new Loader();

        public function Stage3DLoadBytesImageTest() {
            loader.contentLoaderInfo.addEventListener(Event.COMPLETE, onComplete);
            loader.contentLoaderInfo.addEventListener(IOErrorEvent.IO_ERROR, onError);
            try {
                loader.loadBytes(new Jpg() as ByteArray);
            } catch (e:Error) {
                trace("loadBytes error=" + e.errorID);
                trace("DONE");
            }
        }

        private function onComplete(e:Event):void {
            var c:* = e.currentTarget.content;
            trace("content is Bitmap=" + (c is Bitmap));
            if (c is Bitmap) trace("size=" + Bitmap(c).bitmapData.width + "x" + Bitmap(c).bitmapData.height);
            trace("DONE");
        }

        private function onError(e:Event):void {
            trace("ioError");
            trace("DONE");
        }
    }
}
