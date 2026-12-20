pragma Singleton
import QtQuick
import Quickshell

// Where the columns of a song list sit for a given width, so the header and every row line up.
Singleton {
    function of(w, album, added) {
        const num = 20, end = w - 136;                       // like + length + ⋯ take the last 136 px
        const addedW = added && w > 940 ? 130 : 0;
        const room = end - (num + 44) - addedW;
        const albumW = album && w > 720 ? Math.round(room * 0.36) : 0;
        const titleW = room - albumW - 12;
        return { num: num, title: num + 44, titleW: titleW, album: num + 44 + titleW + 12, albumW: albumW,
                 added: end - addedW, addedW: addedW, end: end };
    }
}
