mod objc

// objc_msgSend for every number of arguments: the compiler passes them as C does.
//
// R is what the method returns: `objc.msg1<bool, ns_string_t>(a, s, b)`, or taken from where the result goes.

#linkid objc_msgSend
pub fn msg0<R>(anyptr to, sel_t sel):R

#linkid objc_msgSend
pub fn msg1<R, A>(anyptr to, sel_t sel, A a):R

#linkid objc_msgSend
pub fn msg2<R, A, B>(anyptr to, sel_t sel, A a, B b):R

#linkid objc_msgSend
pub fn msg3<R, A, B, C>(anyptr to, sel_t sel, A a, B b, C c):R

#linkid objc_msgSend
pub fn msg4<R, A, B, C, D>(anyptr to, sel_t sel, A a, B b, C c, D d):R

#linkid objc_msgSend
pub fn msg5<R, A, B, C, D, E>(anyptr to, sel_t sel, A a, B b, C c, D d, E e):R

#linkid objc_msgSend
pub fn msg6<R, A, B, C, D, E, F>(anyptr to, sel_t sel, A a, B b, C c, D d, E e, F f):R

#linkid objc_msgSend
pub fn msg7<R, A, B, C, D, E, F, G>(anyptr to, sel_t sel, A a, B b, C c, D d, E e, F f, G g):R

#linkid objc_msgSend
pub fn msg8<R, A, B, C, D, E, F, G, H>(anyptr to, sel_t sel, A a, B b, C c, D d, E e, F f, G g, H h):R

#linkid objc_msgSend
pub fn msg9<R, A, B, C, D, E, F, G, H, I>(anyptr to, sel_t sel, A a, B b, C c, D d, E e, F f, G g, H h, I i):R

#linkid objc_msgSend
pub fn msg10<R, A, B, C, D, E, F, G, H, I, J>(anyptr to, sel_t sel, A a, B b, C c, D d, E e, F f, G g, H h, I i, J j):R

#linkid objc_msgSend
pub fn msg11<R, A, B, C, D, E, F, G, H, I, J, K>(anyptr to, sel_t sel, A a, B b, C c, D d, E e, F f, G g, H h, I i, J j, K k):R

#linkid objc_msgSend
pub fn msg12<R, A, B, C, D, E, F, G, H, I, J, K, L>(anyptr to, sel_t sel, A a, B b, C c, D d, E e, F f, G g, H h, I i, J j, K k, L l):R

// The method of the class above: `to` is made by `above`.

#linkid objc_msgSendSuper
pub fn super0<R>(ptr<super_t> to, sel_t sel):R

#linkid objc_msgSendSuper
pub fn super1<R, A>(ptr<super_t> to, sel_t sel, A a):R

#linkid objc_msgSendSuper
pub fn super2<R, A, B>(ptr<super_t> to, sel_t sel, A a, B b):R

#linkid objc_msgSendSuper
pub fn super3<R, A, B, C>(ptr<super_t> to, sel_t sel, A a, B b, C c):R

#linkid objc_msgSendSuper
pub fn super4<R, A, B, C, D>(ptr<super_t> to, sel_t sel, A a, B b, C c, D d):R

#linkid objc_msgSendSuper
pub fn super5<R, A, B, C, D, E>(ptr<super_t> to, sel_t sel, A a, B b, C c, D d, E e):R
