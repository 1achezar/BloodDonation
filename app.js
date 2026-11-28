// ============================================================================
// Blood Donation — Full-Stack Frontend (Cloudflare Pages + Supabase RPCs)
// Automatically uses /api/* when hosted on Cloudflare Pages, and falls back
// gracefully to local synthetic mock data when opened offline via file://.
// ============================================================================

const MOCK_DB = {
  donations: [
    {
      publicAccessCode: "NCTH-9912-AX71-883K",
      dinIsbt128: "B000126000101",
      donationDate: "2026-11-20",
      donationType: "Whole Blood (450 ml)",
      centerName: "National Center of Transfusion Hematology (NCTH)",
      centerCity: "Sofia",
      bloodType: "O+",
      isSafeForRelease: true,
      smsOptIn: true,
      phoneLast4: "1001",
      components: [
        {
          id: 1,
          isbtProductCode: "E0369V00",
          componentType: "Leukoreduced Red Blood Cells (RBC-LR)",
          volumeMl: 280,
          storageTemp: "+2°C to +6°C",
          storageLocation: "Fridge-1 / Shelf A",
          expiresAt: "2027-01-01",
          status: "Available",
          hospitalCity: null,
          transfusedAt: null
        },
        {
          id: 2,
          isbtProductCode: "E0992V00",
          componentType: "Fresh Frozen Plasma (FFP)",
          volumeMl: 240,
          storageTemp: "-25°C or below",
          storageLocation: "Freezer-2 / Rack 4",
          expiresAt: "2027-11-20",
          status: "Available",
          hospitalCity: null,
          transfusedAt: null
        }
      ]
    },
    {
      publicAccessCode: "NCTH-7741-KP09-441M",
      dinIsbt128: "B000126000088",
      donationDate: "2026-10-25",
      donationType: "Whole Blood (450 ml)",
      centerName: "National Center of Transfusion Hematology (NCTH)",
      centerCity: "Sofia",
      bloodType: "A-",
      isSafeForRelease: true,
      smsOptIn: true,
      phoneLast4: "1002",
      components: [
        {
          id: 3,
          isbtProductCode: "E0369V00",
          componentType: "Leukoreduced Red Blood Cells (RBC-LR)",
          volumeMl: 275,
          storageTemp: "+2°C to +6°C",
          storageLocation: "Dispatched",
          expiresAt: "2026-12-06",
          status: "Transfused",
          hospitalCity: "Sofia",
          transfusedAt: "2026-11-26"
        }
      ]
    },
    {
      publicAccessCode: "NCTH-5530-MN44-219Q",
      dinIsbt128: "B000226000055",
      donationDate: "2026-11-22",
      donationType: "Plateletpheresis",
      centerName: "Regional Center of Transfusion Hematology - Plovdiv",
      centerCity: "Plovdiv",
      bloodType: "B+",
      isSafeForRelease: true,
      smsOptIn: false,
      phoneLast4: "1003",
      components: [
        {
          id: 4,
          isbtProductCode: "E2972V00",
          componentType: "Apheresis Platelets (PLT-Aph)",
          volumeMl: 260,
          storageTemp: "+20°C to +24°C",
          storageLocation: "Agitator-1",
          expiresAt: "2026-11-29",
          status: "Available",
          hospitalCity: null,
          transfusedAt: null
        }
      ]
    },
    {
      publicAccessCode: "NCTH-1102-ZZ99-772P",
      dinIsbt128: "B000326000001",
      donationDate: "2026-09-14",
      donationType: "Whole Blood (450 ml)",
      centerName: "Regional Center of Transfusion Hematology - Varna",
      centerCity: "Varna",
      bloodType: "O-",
      isSafeForRelease: false,
      smsOptIn: false,
      phoneLast4: "1005",
      components: [
        {
          id: 5,
          isbtProductCode: "E0369V00",
          componentType: "Red Blood Cells (RBC)",
          volumeMl: 270,
          storageTemp: "+2°C to +6°C",
          storageLocation: "Quarantine-Discard",
          expiresAt: "2026-10-26",
          status: "Discarded",
          hospitalCity: null,
          transfusedAt: null
        }
      ]
    }
  ]
};

const ALL_BLOOD_TYPES = ["O-", "O+", "A-", "A+", "B-", "B+", "AB-", "AB+"];

const TIMELINE_STEPS = [
  { key: "Collected", label: "1. Collected" },
  { key: "Quarantine", label: "2. Lab Testing" },
  { key: "Available", label: "3. In Blood Bank" },
  { key: "Dispatched", label: "4. Sent to Hospital" },
  { key: "Transfused", label: "5. Helped a Patient" }
];

let useLiveApi = false;

// ---- Navigation / Routing ----
function switchView(viewName) {
  const validViews = ["home", "check", "benefits"];
  const target = validViews.includes(viewName) ? viewName : "home";

  document.querySelectorAll(".view").forEach((section) => {
    const isTarget = section.id === `view-${target}`;
    section.classList.toggle("active", isTarget);
    section.hidden = !isTarget;
  });

  document.querySelectorAll(".nav-link").forEach((link) => {
    link.classList.toggle("active", link.dataset.nav === target);
  });

  const nav = document.getElementById("mainNav");
  const toggle = document.getElementById("navToggle");
  nav.classList.remove("open");
  toggle.setAttribute("aria-expanded", "false");
}

function handleHashChange() {
  const hash = (window.location.hash || "#home").replace("#", "");
  switchView(hash);
}

// ---- Home Inventory & Stats ----
function computeMockInventory() {
  const countsByType = {};
  ALL_BLOOD_TYPES.forEach((t) => (countsByType[t] = 0));

  let availableComponents = 0;
  let transfusedComponents = 0;
  let totalComponents = 0;

  MOCK_DB.donations.forEach((donation) => {
    donation.components.forEach((comp) => {
      totalComponents += 1;
      if (comp.status === "Available") {
        availableComponents += 1;
        countsByType[donation.bloodType] = (countsByType[donation.bloodType] || 0) + 1;
      } else if (comp.status === "Transfused") {
        transfusedComponents += 1;
      }
    });
  });

  return {
    countsByType,
    stats: {
      trackedDonations: MOCK_DB.donations.length,
      availableComponents,
      transfusedComponents,
      totalComponents
    }
  };
}

function renderInventoryData({ countsByType, stats }) {
  const stockGrid = document.getElementById("stockGrid");
  stockGrid.innerHTML = ALL_BLOOD_TYPES.map((type) => {
    const count = Number(countsByType?.[type] || 0);
    const barClass = count === 0 ? "bar-critical" : count === 1 ? "bar-low" : "bar-healthy";
    return `
      <div class="stock-item">
        <div class="stock-type">${type}</div>
        <div class="stock-units">${count} ${count === 1 ? "unit" : "units"}</div>
        <div class="stock-bar"><span class="${barClass}"></span></div>
      </div>
    `;
  }).join("");

  const statsRow = document.getElementById("homeStats");
  statsRow.innerHTML = `
    <div class="stat-box">
      <div class="stat-value">${stats.trackedDonations}</div>
      <div class="stat-label">Tracked Donations (ISBT 128)</div>
    </div>
    <div class="stat-box">
      <div class="stat-value">${stats.availableComponents}</div>
      <div class="stat-label">Components Available in Banks</div>
    </div>
    <div class="stat-box">
      <div class="stat-value">${stats.transfusedComponents}</div>
      <div class="stat-label">Patients Helped (Transfused)</div>
    </div>
    <div class="stat-box">
      <div class="stat-value">${stats.totalComponents}</div>
      <div class="stat-label">Total Components Processed</div>
    </div>
  `;
}

async function loadHomeDashboard() {
  const badge = document.getElementById("modeBadge");
  if (window.location.protocol !== "file:") {
    try {
      const res = await fetch("/api/inventory", { headers: { Accept: "application/json" } });
      if (res.ok) {
        const data = await res.json();
        useLiveApi = true;
        if (badge) {
          badge.textContent = "Live Supabase";
          badge.classList.add("pill-success");
        }
        renderInventoryData(data);
        return;
      }
    } catch {
      // Fallback to local mock data if Workers/Supabase are not configured yet
    }
  }

  useLiveApi = false;
  if (badge) {
    badge.textContent = "Local Mock";
  }
  renderInventoryData(computeMockInventory());
}

// ---- Check Donation Lookup ----
function getStatusBadge(status) {
  switch (status) {
    case "Available":
      return `<span class="pill pill-info">Available in Blood Bank</span>`;
    case "Transfused":
      return `<span class="pill pill-success">Transfused (Helped a Patient)</span>`;
    case "Dispatched":
      return `<span class="pill pill-info">Dispatched to Hospital</span>`;
    case "Quarantine":
      return `<span class="pill pill-warning">Testing (Quarantine)</span>`;
    case "Discarded":
      return `<span class="pill pill-danger">Discarded</span>`;
    default:
      return `<span class="pill pill-neutral">${escapeHtml(status)}</span>`;
  }
}

function getTimelineStepIndex(status) {
  switch (status) {
    case "Quarantine":
      return 1;
    case "Available":
      return 2;
    case "Dispatched":
      return 3;
    case "Transfused":
      return 4;
    default:
      return 1;
  }
}

async function fetchDonationStatus(cleanCode) {
  if (useLiveApi) {
    const res = await fetch("/api/check", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ code: cleanCode })
    });
    const data = await res.json();
    if (!res.ok) {
      throw new Error(data?.error || "Lookup failed.");
    }
    return data;
  }

  const found = MOCK_DB.donations.find(
    (d) => d.publicAccessCode.toUpperCase() === cleanCode
  );
  return found ? { found: true, ...found } : { found: false };
}

async function renderDonationResult(codeInput) {
  const container = document.getElementById("lookupResult");
  const cleanCode = codeInput.trim().toUpperCase();

  if (!cleanCode) {
    container.innerHTML = "";
    return;
  }

  if (useLiveApi) {
    container.innerHTML = `<div class="card"><p class="muted-text" style="margin:0;">Checking donation status securely...</p></div>`;
  }

  let donation;
  try {
    donation = await fetchDonationStatus(cleanCode);
  } catch (err) {
    container.innerHTML = `
      <div class="alert alert-warning">
        <strong>Lookup unavailable:</strong> ${escapeHtml(err.message)}
      </div>
    `;
    return;
  }

  if (!donation?.found) {
    container.innerHTML = `
      <div class="alert alert-warning">
        <strong>No donation found for code <code>${escapeHtml(cleanCode)}</code>.</strong>
        <p class="muted-text" style="margin: 0.4rem 0 0;">Please double-check the access code on your donation slip or try one of the sample codes above.</p>
      </div>
    `;
    return;
  }

  // Privacy & Medical Ethics Rule: Never display infectious marker details online.
  if (!donation.isSafeForRelease) {
    container.innerHTML = `
      <div class="card">
        <div class="donation-summary">
          <div>
            <span class="pill pill-warning">Action Required</span>
            <h2 style="margin: 0.5rem 0 0.25rem;">Please Contact Your Blood Center</h2>
            <p class="muted-text" style="margin: 0;">
              For your privacy and medical safety, detailed laboratory results requiring follow-up are never displayed online.
              Please contact <strong>${escapeHtml(donation.centerName)}</strong> (${escapeHtml(donation.centerCity)}) for a confidential consultation.
            </p>
          </div>
          <span class="pill pill-neutral">DIN: ${escapeHtml(donation.dinIsbt128)}</span>
        </div>
        <div class="meta-list">
          <span><strong>Donation Date:</strong> ${escapeHtml(donation.donationDate)}</span>
          <span><strong>Center:</strong> ${escapeHtml(donation.centerCity)}</span>
        </div>
      </div>
    `;
    return;
  }

  const components = donation.components || [];
  const componentsHtml = components.map((comp) => {
    const activeIdx = getTimelineStepIndex(comp.status);
    const timelineHtml = TIMELINE_STEPS.map((step, idx) => {
      let cls = "timeline-step";
      if (idx < activeIdx || (comp.status === "Transfused" && idx === 4)) {
        cls += " done";
      } else if (idx === activeIdx) {
        cls += " current";
      }
      return `<div class="${cls}">${step.label}</div>`;
    }).join("");

    const canSimulateTransfusion = comp.status === "Available";
    const simulateButton = canSimulateTransfusion
      ? `<button type="button" class="btn btn-secondary btn-sm" data-simulate-component="${comp.id}" data-code="${escapeHtml(donation.publicAccessCode)}">Simulate Hospital Transfusion</button>`
      : "";

    const patientNotice =
      comp.status === "Transfused"
        ? `<div class="alert alert-success" style="margin-top: 0.75rem;">
             <strong>Thank you!</strong> This component was transfused${comp.transfusedAt ? ` on <strong>${escapeHtml(comp.transfusedAt)}</strong>` : ""}${comp.hospitalCity ? ` in <strong>${escapeHtml(comp.hospitalCity)}</strong>` : ""} and helped save a patient's life.
           </div>`
        : "";

    return `
      <div class="component-card">
        <div class="component-header">
          <div>
            <strong>${escapeHtml(comp.componentType)}</strong>
            <div class="muted-text">ISBT Product: <code>${escapeHtml(comp.isbtProductCode)}</code> • ${comp.volumeMl} ml • Storage: ${escapeHtml(comp.storageTemp)}</div>
          </div>
          <div style="display:flex; gap:0.5rem; align-items:center; flex-wrap:wrap;">
            ${getStatusBadge(comp.status)}
            ${simulateButton}
          </div>
        </div>
        <div class="timeline">${timelineHtml}</div>
        <div class="meta-list">
          <span><strong>Location:</strong> ${escapeHtml(comp.storageLocation)}</span>
          <span><strong>Expires:</strong> ${escapeHtml(comp.expiresAt)}</span>
        </div>
        ${patientNotice}
      </div>
    `;
  }).join("");

  const smsStatusText = donation.smsOptIn
    ? `<span class="pill pill-success">SMS Alerts Enabled</span>`
    : `<span class="pill pill-neutral">SMS Alerts Disabled</span>`;

  const phonePlaceholder = useLiveApi
    ? "Confirm last 4 digits of your phone"
    : `Confirm last 4 phone digits (demo: ${donation.phoneLast4})`;

  const smsActionHtml = donation.smsOptIn
    ? `<p class="muted-text" style="margin: 0.5rem 0 0;">You are opted in to receive an anonymized notification when a component from this donation is transfused or after 60 days.</p>`
    : `<form id="smsOptInForm" class="sms-form" data-code="${escapeHtml(donation.publicAccessCode)}">
         <input type="text" id="phoneLast4Input" maxlength="4" pattern="[0-9]{4}" placeholder="${escapeHtml(phonePlaceholder)}" required />
         <button type="submit" class="btn btn-primary btn-sm">Enable Alerts</button>
       </form>`;

  container.innerHTML = `
    <div class="card">
      <div class="donation-summary">
        <div>
          <span class="pill pill-success">Verified Safe Donation</span>
          <h2 style="margin: 0.5rem 0 0.25rem;">${escapeHtml(donation.donationType)} — Blood Group ${escapeHtml(donation.bloodType)}</h2>
          <p class="muted-text" style="margin: 0;">${escapeHtml(donation.centerName)}</p>
        </div>
        <span class="pill pill-neutral">DIN: ${escapeHtml(donation.dinIsbt128)}</span>
      </div>
      <div class="meta-list">
        <span><strong>Donation Date:</strong> ${escapeHtml(donation.donationDate)}</span>
        <span><strong>Access Code:</strong> <code>${escapeHtml(donation.publicAccessCode)}</code></span>
        <span><strong>Components Produced:</strong> ${components.length}</span>
      </div>
    </div>

    ${componentsHtml}

    <div class="card sms-box">
      <div class="card-header-row">
        <h3 style="margin:0;">Notifications When Your Blood Helps Someone</h3>
        ${smsStatusText}
      </div>
      <p class="muted-text" style="margin: 0.4rem 0 0;">
        For GDPR &amp; patient privacy, notifications never contain hospital ward details, timestamps, or recipient identity.
      </p>
      ${smsActionHtml}
    </div>
  `;
}

// ---- Eligibility Calculator ----
function calculateEligibility({ isFirstTime, lastDateStr, sex, hbValue }) {
  const output = document.getElementById("eligibilityResult");
  const minHb = sex === "F" ? 125 : 135;

  if (hbValue && hbValue < minHb) {
    output.innerHTML = `
      <span class="pill pill-warning">Temporary Deferral Recommended</span>
      <h3 style="margin-top:0.75rem;">Hemoglobin Below Minimum</h3>
      <p>Your entered hemoglobin (<strong>${hbValue} g/L</strong>) is below the required minimum of <strong>${minHb} g/L</strong> for ${sex === "F" ? "females" : "males"}.</p>
      <p class="muted-text">Consult your physician and focus on iron-rich nutrition before your next screening.</p>
    `;
    return;
  }

  if (isFirstTime) {
    output.innerHTML = `
      <span class="pill pill-success">Eligible Today</span>
      <h3 style="margin-top:0.75rem;">Welcome, First-Time Donor!</h3>
      <p>Assuming you meet general health criteria (age 18–65, weight ≥ 50 kg, min ${minHb} g/L Hb), you can donate today at your nearest blood center.</p>
    `;
    return;
  }

  if (!lastDateStr) {
    output.innerHTML = `
      <span class="pill pill-warning">Missing Date</span>
      <p style="margin-top:0.6rem;">Please select your last donation date or click <em>"I am a first-time donor"</em>.</p>
    `;
    return;
  }

  const lastDate = new Date(`${lastDateStr}T00:00:00`);
  const today = new Date();
  today.setHours(0, 0, 0, 0);

  const nextEligible = new Date(lastDate);
  nextEligible.setDate(nextEligible.getDate() + 60);

  const diffDays = Math.floor((today - lastDate) / (1000 * 60 * 60 * 24));
  const remaining = 60 - diffDays;

  if (diffDays < 0) {
    output.innerHTML = `
      <span class="pill pill-warning">Invalid Date</span>
      <p style="margin-top:0.6rem;">The last donation date cannot be in the future.</p>
    `;
    return;
  }

  if (remaining <= 0) {
    output.innerHTML = `
      <span class="pill pill-success">Eligible Today</span>
      <h3 style="margin-top:0.75rem;">60-Day Interval Completed</h3>
      <p>It has been <strong>${diffDays} days</strong> since your last whole blood donation (${lastDateStr}). You are eligible to donate again!</p>
    `;
  } else {
    const formattedNext = nextEligible.toISOString().slice(0, 10);
    output.innerHTML = `
      <span class="pill pill-info">${remaining} Days Remaining</span>
      <h3 style="margin-top:0.75rem;">Next Eligible Date: ${formattedNext}</h3>
      <p>Bulgarian law requires at least <strong>60 days</strong> between whole blood donations (${diffDays}/60 days completed).</p>
    `;
  }
}

// ---- Utilities ----
function showToast(message) {
  const toast = document.getElementById("toast");
  toast.textContent = message;
  toast.hidden = false;
  clearTimeout(window.__toastTimer);
  window.__toastTimer = setTimeout(() => {
    toast.hidden = true;
  }, 5000);
}

function escapeHtml(value) {
  return String(value)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

// ---- Event Wiring ----
document.addEventListener("DOMContentLoaded", () => {
  loadHomeDashboard();
  handleHashChange();
  window.addEventListener("hashchange", handleHashChange);

  const navToggle = document.getElementById("navToggle");
  const mainNav = document.getElementById("mainNav");
  navToggle.addEventListener("click", () => {
    const isOpen = mainNav.classList.toggle("open");
    navToggle.setAttribute("aria-expanded", String(isOpen));
  });

  document.getElementById("heroLookupForm").addEventListener("submit", (e) => {
    e.preventDefault();
    const code = document.getElementById("heroCodeInput").value.trim();
    document.getElementById("checkCodeInput").value = code;
    window.location.hash = "#check";
    renderDonationResult(code);
  });

  document.getElementById("checkLookupForm").addEventListener("submit", (e) => {
    e.preventDefault();
    const code = document.getElementById("checkCodeInput").value;
    renderDonationResult(code);
  });

  document.addEventListener("click", async (e) => {
    const sampleBtn = e.target.closest("[data-sample-code]");
    if (sampleBtn) {
      const code = sampleBtn.dataset.sampleCode;
      document.getElementById("checkCodeInput").value = code;
      renderDonationResult(code);
      return;
    }

    const simBtn = e.target.closest("[data-simulate-component]");
    if (simBtn) {
      const compId = Number(simBtn.dataset.simulateComponent);
      const code = simBtn.dataset.code;

      if (useLiveApi) {
        try {
          const res = await fetch("/api/simulate-transfusion", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ code, componentId: compId })
          });
          const result = await res.json();
          if (!res.ok || !result.ok) {
            showToast(result.error || "Simulation disabled or unavailable.");
            return;
          }
          await loadHomeDashboard();
          await renderDonationResult(code);
          let toastMsg = "Component marked Transfused in Supabase!";
          if (result.smsQueued) {
            if (result.smsDispatch?.sent > 0) {
              toastMsg = "Component marked Transfused & SMS sent via TextBee!";
            } else {
              toastMsg = "Component marked Transfused & SMS queued in Supabase (dry-run mode).";
            }
          }
          showToast(toastMsg);
        } catch (err) {
          showToast(err.message || "Simulation request failed.");
        }
        return;
      }

      const donation = MOCK_DB.donations.find((d) => d.publicAccessCode === code);
      const comp = donation?.components.find((c) => c.id === compId);
      if (comp && comp.status === "Available") {
        comp.status = "Transfused";
        comp.storageLocation = "Dispatched";
        comp.hospitalCity = donation.centerCity;
        comp.transfusedAt = new Date().toISOString().slice(0, 10);
        renderInventoryData(computeMockInventory());
        renderDonationResult(code);

        if (donation.smsOptIn) {
          showToast(`SMS queued: "Thank you! Your ${comp.componentType} just helped a patient."`);
        } else {
          showToast("Simulated transfusion recorded. Enable alerts below to test notifications.");
        }
      }
    }
  });

  document.addEventListener("submit", async (e) => {
    if (e.target.id === "smsOptInForm") {
      e.preventDefault();
      const code = e.target.dataset.code;
      const last4 = document.getElementById("phoneLast4Input").value.trim();

      if (useLiveApi) {
        try {
          const res = await fetch("/api/sms-opt-in", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ code, phoneLast4: last4 })
          });
          const result = await res.json();
          if (!res.ok || !result.ok) {
            showToast(result.error || "Phone verification failed.");
            return;
          }
          await renderDonationResult(code);
          showToast("Notifications enabled in Supabase!");
        } catch (err) {
          showToast(err.message || "Request failed.");
        }
        return;
      }

      const donation = MOCK_DB.donations.find((d) => d.publicAccessCode === code);
      if (!donation) return;

      if (last4 !== donation.phoneLast4) {
        showToast(`Phone verification failed. (Demo hint: last 4 digits are ${donation.phoneLast4})`);
        return;
      }

      donation.smsOptIn = true;
      renderDonationResult(code);
      showToast("SMS notifications enabled for this donation!");
    }
  });

  document.getElementById("eligibilityForm").addEventListener("submit", (e) => {
    e.preventDefault();
    const lastDateStr = document.getElementById("lastDonationDate").value;
    const sex = document.getElementById("donorSex").value;
    const hbRaw = document.getElementById("donorHb").value;
    calculateEligibility({
      isFirstTime: false,
      lastDateStr,
      sex,
      hbValue: hbRaw ? Number(hbRaw) : null
    });
  });

  document.getElementById("firstTimeBtn").addEventListener("click", () => {
    const sex = document.getElementById("donorSex").value;
    const hbRaw = document.getElementById("donorHb").value;
    calculateEligibility({
      isFirstTime: true,
      lastDateStr: null,
      sex,
      hbValue: hbRaw ? Number(hbRaw) : null
    });
  });
});
