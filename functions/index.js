const {setGlobalOptions} = require("firebase-functions");
const {onDocumentCreated, onDocumentUpdated} = require("firebase-functions/v2/firestore");
const admin = require("firebase-admin");

setGlobalOptions({maxInstances: 10});

admin.initializeApp();

const db = admin.firestore();
const messaging = admin.messaging();

function toStringData(data = {}) {
	const mapped = {};
	for (const [key, value] of Object.entries(data)) {
		if (value === undefined || value === null) continue;
		mapped[key] = String(value);
	}
	return mapped;
}

async function sendTopicNotificationOnce({
	eventKey,
	topic,
	title,
	body,
	type,
	referenceId,
	payload,
}) {
	if (!eventKey || !topic) return false;

	const ref = db.collection("notifications").doc(eventKey);
	const createdAt = new Date().toISOString();

	const shouldSend = await db.runTransaction(async (tx) => {
		const snap = await tx.get(ref);
		if (snap.exists) return false;

		tx.set(ref, {
			id: eventKey,
			event_key: eventKey,
			title,
			body,
			type,
			reference_id: referenceId || null,
			target_topic: topic,
			payload: payload || {},
			created_at: createdAt,
			sent: false,
			sent_at: null,
		});
		return true;
	});

	if (!shouldSend) return false;

	await messaging.send({
		topic,
		notification: {title, body},
		data: toStringData({
			type,
			reference_id: referenceId,
			event_key: eventKey,
			...(payload || {}),
		}),
	});

	await ref.set(
		{
			sent: true,
			sent_at: new Date().toISOString(),
		},
		{merge: true},
	);

	return true;
}

exports.onSupplyCreated = onDocumentCreated("supplies/{supplyId}", async (event) => {
	const data = event.data ? event.data.data() : null;
	if (!data) return;

	const supplyId = event.params.supplyId;
	const outletId = String(data.outlet_id || "").trim();
	if (!outletId) return;

	await Promise.all([
		sendTopicNotificationOnce({
			eventKey: `supply_dispatched_outlet_${supplyId}`,
			topic: `outlet_${outletId}`,
			title: "New supply dispatched",
			body: "Factory dispatched stock to your outlet. Please confirm receipt.",
			type: "supply_dispatched",
			referenceId: supplyId,
			payload: {route: "/outlet/confirm-supply", outlet_id: outletId},
		}),
		sendTopicNotificationOnce({
			eventKey: `supply_dispatched_admin_${supplyId}`,
			topic: "admin",
			title: "Supply dispatched",
			body: `A supply dispatch to outlet ${outletId} needs monitoring.`,
			type: "admin_supply_dispatched",
			referenceId: supplyId,
			payload: {route: "/factory/supply/history", outlet_id: outletId},
		}),
	]);
});

exports.onSupplyStatusChanged = onDocumentUpdated("supplies/{supplyId}", async (event) => {
	const before = event.data.before.data();
	const after = event.data.after.data();
	if (!before || !after) return;

	if (before.status === after.status) return;
	if (after.status !== "confirmed") return;

	const supplyId = event.params.supplyId;
	const outletId = String(after.outlet_id || "").trim();

	await sendTopicNotificationOnce({
		eventKey: `supply_confirmed_admin_${supplyId}`,
		topic: "admin",
		title: "Supply confirmed",
		body: `Outlet ${outletId || "(unknown)"} has confirmed supply receipt.`,
		type: "supply_confirmed",
		referenceId: supplyId,
		payload: {route: "/factory/supply/history", outlet_id: outletId},
	});
});

exports.onRawMaterialRecorded = onDocumentCreated("raw_material_stock/{recordId}", async (event) => {
	const recordId = event.params.recordId;
	await sendTopicNotificationOnce({
		eventKey: `raw_material_admin_${recordId}`,
		topic: "admin",
		title: "Raw material recorded",
		body: "A new raw material stock entry was recorded.",
		type: "admin_raw_material_recorded",
		referenceId: recordId,
		payload: {route: "/factory/raw-material"},
	});
});

exports.onProductionRecorded = onDocumentCreated("production_batches/{batchId}", async (event) => {
	const batchId = event.params.batchId;
	await sendTopicNotificationOnce({
		eventKey: `production_admin_${batchId}`,
		topic: "admin",
		title: "Production batch recorded",
		body: "A new production batch has been recorded.",
		type: "admin_production_recorded",
		referenceId: batchId,
		payload: {route: "/factory/production"},
	});
});

exports.onCreditSaleRecorded = onDocumentCreated("sales/{saleId}", async (event) => {
	const data = event.data ? event.data.data() : null;
	if (!data) return;

	const saleType = String(data.sale_type || "");
	const balance = Number(data.balance || 0);
	if (saleType !== "credit" && balance <= 0) return;

	const saleId = event.params.saleId;
	await sendTopicNotificationOnce({
		eventKey: `credit_sale_admin_${saleId}`,
		topic: "admin",
		title: "Credit sale recorded",
		body: "A credit sale was recorded and needs admin follow-up.",
		type: "admin_credit_sale_recorded",
		referenceId: saleId,
		payload: {route: "/reports"},
	});
});
