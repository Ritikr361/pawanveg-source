<script>
    // Driver Mission pages ki saanjhi madad (16 Oct 2026).
    // MISSION_DEFAULT = functions/products/driverMission.js ka DEFAULT — dono saath badlo.
    var database = firebase.firestore();
    var MISSION_DEFAULT = {
        chalu: true,
        roz: [{ id: 'roz5', orders: 5, rupaye: 20 }, { id: 'roz8', orders: 8, rupaye: 30 }],
        rush: [{ id: 'dinner', naam: 'Dinner rush', shuru: 19, khatam: 22, orders: 4, rupaye: 20 }],
        hafta: [{ id: 'hafta35', orders: 35, rupaye: 100 }],
        gift: [
            { id: 'holder', naam: 'Bike mobile holder', orders: 150 },
            { id: 'earphone', naam: 'Earphones', orders: 300 },
            { id: 'helmet', naam: 'Helmet', orders: 600 },
            { id: 'phone', naam: 'Smartphone', orders: 1500 }
        ],
        ekGrahakRozHadd: 3
    };

    async function missionSettings() {
        try {
            var d = await database.collection('driver_mission_settings').doc('main').get();
            return Object.assign({}, MISSION_DEFAULT, d.exists ? d.data() : {});
        } catch (e) {
            console.log('mission settings', e);
            return Object.assign({}, MISSION_DEFAULT);
        }
    }

    // IST ka din / hafta — server jaisa hi
    var M_IST = 5.5 * 60 * 60 * 1000;
    function missionDin(ms) { return new Date((ms || Date.now()) + M_IST).toISOString().slice(0, 10); }
    function missionHafta(ms) {
        var d = new Date((ms || Date.now()) + M_IST);
        var t = new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()));
        var din = t.getUTCDay() || 7;
        t.setUTCDate(t.getUTCDate() + 4 - din);
        var saal = new Date(Date.UTC(t.getUTCFullYear(), 0, 1));
        return t.getUTCFullYear() + '-W' + Math.ceil(((t - saal) / 86400000 + 1) / 7);
    }

    function mTareekh(t) {
        if (!t) return '';
        var d = t.toDate ? t.toDate() : new Date(t);
        return d.toLocaleDateString('en-IN', { day: '2-digit', month: 'short' }) + ' ' +
            d.toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit' });
    }
    function mEsc(s) {
        return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
            return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
        });
    }
    function mRs(n) { return '₹' + Number(n || 0).toLocaleString('en-IN'); }
    var M_BADGE = { pending: 'warning', approved: 'info', paid: 'success', given: 'success', rejected: 'danger' };
    function mBadge(s) { return '<span class="badge badge-' + (M_BADGE[s] || 'secondary') + '">' + mEsc(s) + '</span>'; }
</script>
