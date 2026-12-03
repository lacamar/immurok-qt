#[cxx_qt::bridge]
pub mod qobject {
    unsafe extern "C++" {
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;
    }

    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[qproperty(QString, status)]
        type Backend = super::BackendRust;

        #[qinvokable]
        fn refresh(self: Pin<&mut Backend>);
    }
}

use core::pin::Pin;
use cxx_qt_lib::QString;

#[derive(Default)]
pub struct BackendRust {
    status: QString,
}

impl qobject::Backend {
    pub fn refresh(self: Pin<&mut Self>) {
        let text = match immurok_client::status::query_status() {
            Ok(s) => format!("{s:?}"),
            Err(e) => e,
        };
        self.set_status(QString::from(text.as_str()));
    }
}
