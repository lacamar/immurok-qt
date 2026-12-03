pragma Singleton
import QtQuick
import com.immurok.settings

QtObject {
    id: rpc
    property var pending: ({})

    function call(op, args, done) {
        const id = Backend.call(op, JSON.stringify(args || {}))
        if (done) pending[id] = { done: done }
        return id
    }

    function stream(kind, args, onEvent, done) {
        const id = Backend.stream(kind, JSON.stringify(args || {}))
        pending[id] = { done: done, event: onEvent }
        return id
    }

    function stop(id) {
        Backend.stop(id)
    }

    function local(op, args) {
        return JSON.parse(Backend.local(op, JSON.stringify(args || {})))
    }

    function friendly(raw) {
        return local("friendly", { raw: String(raw) })
    }

    property Connections wire: Connections {
        target: Backend
        function onResult(id, ok, json) {
            const p = rpc.pending[id]
            delete rpc.pending[id]
            if (p && p.done) p.done(ok, JSON.parse(json))
        }
        function onStreamed(id, json) {
            const p = rpc.pending[id]
            if (p && p.event) p.event(JSON.parse(json))
        }
    }
}
