<script>
    // Khelo pages ki saanjhi madad — settings ke default, tareekh, mahina (16 Oct 2026)
    var database = firebase.firestore();
    var KHELO_DEFAULT = {
        gameRozHadd: 30,
        gameMax: { spin: 15, scratch: 12, catch: 15, tap: 15, memory: 10, chai: 10, quiz: 9 },
        gameBand: { spin: false, scratch: false, catch: false, tap: false, memory: false, chai: false, quiz: false },
        orderCoins: 50,
        hafteKaPehlaBonus: 50,
        streakBonus: 50,
        inaam: [
            { id: 'delivery', naam: 'Free Delivery', emoji: '🛵', coins: 200, rupaye: 35 },
            { id: 'burger', naam: 'Free Burger', emoji: '🍔', coins: 500, rupaye: 60 },
            { id: 'pizza', naam: 'Free Pizza', emoji: '🍕', coins: 1000, rupaye: 120 }
        ],
        gameBudget: 5000,
        creatorBudget: 10000,
        creatorTier: [
            { views: 1000, rupaye: 500 }, { views: 5000, rupaye: 1000 },
            { views: 20000, rupaye: 2500 }, { views: 50000, rupaye: 5000 }
        ],
        creatorMahineMax: 2
    };
    var KHELO_GAMES = { spin: 'Daily Spin', scratch: 'Scratch Card', catch: 'Catch the Pizza', tap: 'Tap the Burger', memory: 'Food Memory', chai: 'Perfect Chai', quiz: 'Food Quiz' };

    // settings — doc na ho to default
    async function kheloSettings() {
        try {
            var d = await database.collection('khelo_settings').doc('main').get();
            return Object.assign({}, KHELO_DEFAULT, d.exists ? d.data() : {});
        } catch (e) {
            console.log('khelo settings', e);
            return Object.assign({}, KHELO_DEFAULT);
        }
    }

    function kheloTareekh(t) {
        if (!t) return '';
        var d = t.toDate ? t.toDate() : new Date(t);
        return d.toLocaleDateString('en-IN', { day: '2-digit', month: 'short' }) + ' ' +
            d.toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit' });
    }

    // is mahine ki pehli tareekh (Timestamp)
    function kheloMahinaShuru() {
        var n = new Date();
        return firebase.firestore.Timestamp.fromDate(new Date(n.getFullYear(), n.getMonth(), 1));
    }

    function kheloEsc(s) {
        return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
            return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
        });
    }

    function kheloRs(n) { return '₹' + Number(n || 0).toLocaleString('en-IN'); }

    // views se creator ka ₹ (tier)
    function kheloTier(views, tiers) {
        var r = 0;
        (tiers || []).slice().sort(function (a, b) { return a.views - b.views; }).forEach(function (t) {
            if (views >= t.views) r = t.rupaye;
        });
        return r;
    }

    var KHELO_BADGE = { pending: 'warning', approved: 'info', paid: 'success', rejected: 'danger', 'budget-full': 'dark' };
    function kheloBadge(s) {
        return '<span class="badge badge-' + (KHELO_BADGE[s] || 'secondary') + '">' + kheloEsc(s) + '</span>';
    }
</script>
