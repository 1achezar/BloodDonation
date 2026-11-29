// ============================================================================
// Blood Donation — Full-Stack Frontend (Cloudflare Pages + Supabase + Twilio)
// Styled after BloodConnect (DM Sans / warm crimson aesthetic) with automatic
// live Supabase RPC detection and graceful offline mock fallback.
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

const ALL_BLOOD_TYPES = ["A+", "B-", "O+", "AB-", "A-", "B+", "O-", "AB+"];

const BG_LABELS = {
  "Whole Blood (450 ml)": "Пълна кръв (450 мл)",
  "Double Red Cells": "Двойни еритроцити",
  "Plateletpheresis": "Тромбоцитафереза",
  "Apheresis Platelets": "Аферезни тромбоцити",
  "Apheresis Plasma": "Аферезна плазма",
  "Leukoreduced Red Blood Cells (RBC-LR)": "Обезлевкоцитени червени кръвни клетки",
  "Red Blood Cells (RBC)": "Червени кръвни клетки",
  "Fresh Frozen Plasma (FFP)": "Прясно замразена плазма",
  "Apheresis Platelets (PLT-Aph)": "Аферезни тромбоцити",
  "Cryoprecipitate (CRYO)": "Криопреципитат",
  "National Center of Transfusion Hematology (NCTH)": "Национален център по трансфузионна хематология (НЦТХ)",
  "Regional Center of Transfusion Hematology - Plovdiv": "Районен център по трансфузионна хематология – Пловдив",
  "Regional Center of Transfusion Hematology - Varna": "Районен център по трансфузионна хематология – Варна",
  "Regional Center of Transfusion Hematology - Pleven": "Районен център по трансфузионна хематология – Плевен",
  "Hospital Blood Bank - UMHAT Burgas": "Болнична кръвна банка – УМБАЛ Бургас",
  "Blood Bank - Refrigerator A2": "Кръвна банка – Хладилник A2",
  "Fridge-1 / Shelf A": "Хладилник 1 / Рафт A",
  "Fridge-1 / Shelf B": "Хладилник 1 / Рафт B",
  "Freezer-2 / Rack 4": "Фризер 2 / Стелаж 4",
  "Blood Bank": "Кръвна банка",
  "Dispatched": "Изпратена",
  "Quarantine": "Карантина",
  "Quarantine-Discard": "Карантина / Бракувана",
  "Sofia": "София",
  "Plovdiv": "Пловдив",
  "Varna": "Варна",
  "Pleven": "Плевен",
  "Burgas": "Бургас",
  "Stara Zagora": "Стара Загора",
  "+2°C to +6°C": "+2°C до +6°C",
  "-25°C or below": "-25°C или по-ниска",
  "+20°C to +24°C": "+20°C до +24°C",
  "+20°C to +24°C (Agitated)": "+20°C до +24°C (Разклащане)"
};

function tBg(value) {
  if (!value) return "";
  return BG_LABELS[value] || value;
}

const TIMELINE_STEPS = [
  { key: "Collected", label: "1. Взета" },
  { key: "Quarantine", label: "2. Лаб. изследвания" },
  { key: "Available", label: "3. В кръвен център" },
  { key: "Dispatched", label: "4. Изпратена в болница" },
  { key: "Transfused", label: "5. Помогна на пациент" }
];

let useLiveApi = false;
let currentInventory = null;
let selectedBloodType = "O+";

// ---- Mobile Menu & Scroll-Spy ----
function setupNavigation() {
  const menuBtn = document.getElementById("menuBtn");
  const nav = document.getElementById("navigation");

  menuBtn.addEventListener("click", () => {
    const isOpen = nav.classList.toggle("open");
    menuBtn.setAttribute("aria-expanded", String(isOpen));
  });

  document.querySelectorAll("#navigation a").forEach((link) => {
    link.addEventListener("click", () => {
      nav.classList.remove("open");
      menuBtn.setAttribute("aria-expanded", "false");
    });
  });

  const sections = document.querySelectorAll("main section[id]");
  const navLinks = document.querySelectorAll("#navigation a");

  window.addEventListener("scroll", () => {
    let current = "home";
    sections.forEach((sec) => {
      if (window.scrollY >= sec.offsetTop - 130) {
        current = sec.id;
      }
    });
    navLinks.forEach((link) => {
      link.classList.toggle("active", link.getAttribute("href") === `#${current}`);
    });
  });
}

// ---- Inventory & Hero Donor Card ----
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

function updateSelectedBloodDisplay(bloodType) {
  selectedBloodType = bloodType;
  const count = Number(currentInventory?.countsByType?.[bloodType] || 0);
  const unitLabel = `${count} ${count === 1 ? "единица" : "единици"} в наличност`;

  const heroType = document.getElementById("heroSelectedType");
  const heroUnits = document.getElementById("heroSelectedUnits");
  if (heroType) heroType.textContent = bloodType;
  if (heroUnits) heroUnits.textContent = unitLabel;

  const feedback = document.getElementById("bloodFeedback");
  if (feedback) {
    feedback.textContent = `Избрана е ${bloodType} (${unitLabel}). Всяка кръвна група може да помогне.`;
  }

  document.querySelectorAll("#bloodGrid button").forEach((btn) => {
    btn.classList.toggle("selected", btn.dataset.blood === bloodType);
  });
}

function renderInventoryData(inventory) {
  currentInventory = inventory;
  const { countsByType, stats } = inventory;

  const bloodGrid = document.getElementById("bloodGrid");
  bloodGrid.innerHTML = ALL_BLOOD_TYPES.map((type) => {
    const count = Number(countsByType?.[type] || 0);
    const isSelected = type === selectedBloodType ? "selected" : "";
    return `
      <button type="button" class="${isSelected}" data-blood="${type}">
        <span>${type}</span>
        <small>${count} ${count === 1 ? "ед." : "ед."}</small>
      </button>
    `;
  }).join("");

  updateSelectedBloodDisplay(selectedBloodType);

  const donationWord = stats.trackedDonations === 1 ? "проследено дарение" : "проследени дарения";
  const unitWord = stats.availableComponents === 1 ? "единица в центровете" : "единици в центровете";
  const patientWord = stats.transfusedComponents === 1 ? "подпомогнат пациент" : "подпомогнати пациенти";

  document.getElementById("homeStats").innerHTML = `
    <div>
      <h2>${stats.trackedDonations} ${donationWord}</h2>
      <p>Всяка единица носи уникален ISBT 128 код</p>
    </div>
    <div>
      <h2>${stats.availableComponents} ${unitWord}</h2>
      <p>Общо ${stats.totalComponents} обработени и изследвани компонента</p>
    </div>
    <div>
      <h2>${stats.transfusedComponents} ${patientWord}</h2>
      <p>Вашата първа стъпка може да означава всичко</p>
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
          badge.classList.add("live");
        }
        renderInventoryData(data);
        return;
      }
    } catch {
      // Fall back to local mock dataset when running offline or before backend key is set
    }
  }

  useLiveApi = false;
  if (badge) {
    badge.textContent = "Local Mock";
    badge.classList.remove("live");
  }
  renderInventoryData(computeMockInventory());
}

// ---- Check Donation Lookup ----
function getStatusBadge(status) {
  switch (status) {
    case "Available":
      return `<span class="pill pill-neutral">Налична в кръвния център</span>`;
    case "Transfused":
      return `<span class="pill pill-success">Прелята (Помогна на пациент)</span>`;
    case "Dispatched":
      return `<span class="pill pill-neutral">Изпратена в болница</span>`;
    case "Quarantine":
      return `<span class="pill pill-warning">Изследвания (Карантина)</span>`;
    case "Discarded":
      return `<span class="pill pill-danger">Бракувана</span>`;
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
    container.innerHTML = `<div class="donation-header"><p class="auth-description">Сигурна проверка на статуса на дарението...</p></div>`;
  }

  let donation;
  try {
    donation = await fetchDonationStatus(cleanCode);
  } catch (err) {
    container.innerHTML = `
      <div class="alert alert-warning">
        <strong>Проверката е недостъпна:</strong> ${escapeHtml(err.message)}
      </div>
    `;
    return;
  }

  if (!donation?.found) {
    container.innerHTML = `
      <div class="alert alert-warning">
        <strong>Не е намерено дарение за код <code>${escapeHtml(cleanCode)}</code>.</strong>
        <p style="margin-top: 6px;">Моля, проверете кода за достъп от бележката за дарение или опитайте някой от примерните кодове по-горе.</p>
      </div>
    `;
    return;
  }

  // Privacy & Medical Ethics Rule: Never expose infectious test details online.
  if (!donation.isSafeForRelease) {
    container.innerHTML = `
      <div class="donation-header">
        <div>
          <span class="pill pill-warning">Необходимо е действие</span>
          <h3 style="margin: 8px 0 6px; font-size: 20px;">Моля, свържете се с вашия кръвен център</h3>
          <p class="auth-description">
            За вашата поверителност и медицинска сигурност подробни лабораторни резултати, изискващи уточнение, никога не се показват онлайн.
            Моля, свържете се с <strong>${escapeHtml(tBg(donation.centerName))}</strong> (${escapeHtml(tBg(donation.centerCity))}) за поверителна консултация.
          </p>
          <div class="meta-list">
            <span><strong>Дата на даряване:</strong> ${escapeHtml(donation.donationDate)}</span>
            <span><strong>Център:</strong> ${escapeHtml(tBg(donation.centerCity))}</span>
          </div>
        </div>
        <span class="pill pill-neutral">DIN: ${escapeHtml(donation.dinIsbt128)}</span>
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

    const simulateButton = comp.status === "Available"
      ? `<button type="button" class="secondary-btn btn-sm" data-simulate-component="${comp.id}" data-code="${escapeHtml(donation.publicAccessCode)}">Симулирай болнично преливане</button>`
      : "";

    const patientNotice = comp.status === "Transfused"
      ? `<div class="alert alert-success" style="margin-top: 12px;">
           <strong>Благодарим Ви!</strong> Този компонент беше прелят${comp.transfusedAt ? ` на <strong>${escapeHtml(comp.transfusedAt)}</strong>` : ""}${comp.hospitalCity ? ` в <strong>${escapeHtml(tBg(comp.hospitalCity))}</strong>` : ""} и помогна за спасяването на човешки живот.
         </div>`
      : "";

    return `
      <div class="component-card">
        <div class="component-header">
          <div>
            <strong>${escapeHtml(tBg(comp.componentType))}</strong>
            <div class="auth-description" style="font-size: 12px;">ISBT продукт: <code>${escapeHtml(comp.isbtProductCode)}</code> • ${comp.volumeMl} мл • ${escapeHtml(tBg(comp.storageTemp))}</div>
          </div>
          <div style="display: flex; gap: 8px; align-items: center; flex-wrap: wrap;">
            ${getStatusBadge(comp.status)}
            ${simulateButton}
          </div>
        </div>
        <div class="timeline">${timelineHtml}</div>
        <div class="meta-list">
          <span><strong>Локация:</strong> ${escapeHtml(tBg(comp.storageLocation))}</span>
          <span><strong>Годно до:</strong> ${escapeHtml(comp.expiresAt)}</span>
        </div>
        ${patientNotice}
      </div>
    `;
  }).join("");

  const smsStatusText = donation.smsOptIn
    ? `<span class="pill pill-success">SMS известията са включени</span>`
    : `<span class="pill pill-neutral">SMS известията са изключени</span>`;

  const phonePlaceholder = useLiveApi
    ? "Потвърдете последните 4 цифри на телефона си"
    : `Потвърдете последните 4 цифри (демо: ${donation.phoneLast4})`;

  const smsActionHtml = donation.smsOptIn
    ? `<p class="auth-description" style="margin-top: 8px; font-size: 13px;">Абонирани сте да получавате анонимен SMS чрез Twilio, когато кръвта ви бъде прелята и след 60 дни.</p>`
    : `<form id="smsOptInForm" class="sms-form" data-code="${escapeHtml(donation.publicAccessCode)}">
         <input type="text" id="phoneLast4Input" maxlength="4" pattern="[0-9]{4}" placeholder="${escapeHtml(phonePlaceholder)}" required />
         <button type="submit" class="primary-btn btn-sm">Включи SMS известия</button>
       </form>`;

  container.innerHTML = `
    <div class="donation-header">
      <div>
        <span class="pill pill-success">Потвърдено безопасно дарение</span>
        <h3 style="margin: 8px 0 4px; font-size: 20px;">${escapeHtml(tBg(donation.donationType))} — Кръвна група ${escapeHtml(donation.bloodType)}</h3>
        <p class="auth-description">${escapeHtml(tBg(donation.centerName))}</p>
        <div class="meta-list">
          <span><strong>Дата на даряване:</strong> ${escapeHtml(donation.donationDate)}</span>
          <span><strong>Код за достъп:</strong> <code>${escapeHtml(donation.publicAccessCode)}</code></span>
          <span><strong>Компоненти:</strong> ${components.length}</span>
        </div>
      </div>
      <span class="pill pill-neutral">DIN: ${escapeHtml(donation.dinIsbt128)}</span>
    </div>

    ${componentsHtml}

    <div class="sms-box">
      <div style="display: flex; justify-content: space-between; align-items: center; gap: 10px; flex-wrap: wrap;">
        <h3 style="font-size: 16px;">SMS известие, когато кръвта ви помогне на пациент</h3>
        ${smsStatusText}
      </div>
      <p class="auth-description" style="margin-top: 6px; font-size: 13px;">
        Съгласно GDPR и лекарската тайна SMS съобщенията никога не съдържат отделения, часове или самоличност на пациента.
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
      <span class="pill pill-warning">Препоръчва се временно отлагане</span>
      <h3>Хемоглобин под минимума</h3>
      <p class="auth-description">Въведеният хемоглобин (<strong>${hbValue} g/L</strong>) е под изискуемия минимум от <strong>${minHb} g/L</strong> за ${sex === "F" ? "жени" : "мъже"}.</p>
    `;
    return;
  }

  if (isFirstTime) {
    output.innerHTML = `
      <span class="pill pill-success">Можете да дарите днес</span>
      <h3>Добре дошли, нов кръводарител!</h3>
      <p class="auth-description">Ако отговаряте на общите здравни критерии (възраст 18–65 г., тегло ≥ 50 кг, мин. ${minHb} g/L Hb), можете да дарите днес в най-близкия център.</p>
    `;
    return;
  }

  if (!lastDateStr) {
    output.innerHTML = `
      <span class="pill pill-warning">Липсва дата</span>
      <p class="auth-description" style="margin-top: 10px;">Моля, изберете датата на последното си даряване или натиснете <em>„Дарявам за първи път“</em>.</p>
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
      <span class="pill pill-warning">Невалидна дата</span>
      <p class="auth-description" style="margin-top: 10px;">Датата на последното даряване не може да бъде в бъдещето.</p>
    `;
    return;
  }

  if (remaining <= 0) {
    output.innerHTML = `
      <span class="pill pill-success">Можете да дарите днес</span>
      <h3>60-дневният интервал е изминал</h3>
      <p class="auth-description">Изминали са <strong>${diffDays} дни</strong> от последното ви даряване на пълна кръв (${lastDateStr}). Можете да дарите отново!</p>
    `;
  } else {
    const formattedNext = nextEligible.toISOString().slice(0, 10);
    output.innerHTML = `
      <span class="pill pill-danger">Остават ${remaining} дни</span>
      <h3>Следваща възможна дата: ${formattedNext}</h3>
      <p class="auth-description">Българското законодателство изисква поне <strong>60 дни</strong> между даряванията на пълна кръв (изминали ${diffDays}/60 дни).</p>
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
  setupNavigation();
  loadHomeDashboard();

  document.getElementById("checkLookupForm").addEventListener("submit", (e) => {
    e.preventDefault();
    const code = document.getElementById("checkCodeInput").value;
    renderDonationResult(code);
  });

  document.addEventListener("click", async (e) => {
    const bloodBtn = e.target.closest("#bloodGrid button[data-blood]");
    if (bloodBtn) {
      updateSelectedBloodDisplay(bloodBtn.dataset.blood);
      return;
    }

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
            showToast(result.error || "Симулацията е изключена или недостъпна.");
            return;
          }
          await loadHomeDashboard();
          await renderDonationResult(code);
          let toastMsg = "Компонентът е отбелязан като прелят в Supabase!";
          if (result.smsQueued) {
            toastMsg = result.smsDispatch?.sent > 0
              ? "Компонентът е отбелязан като прелят и SMS е изпратен чрез Twilio!"
              : "Компонентът е отбелязан като прелят и SMS е добавен в опашката.";
          }
          showToast(toastMsg);
        } catch (err) {
          showToast(err.message || "Заявката за симулация не успя.");
        }
        return;
      }

      const donation = MOCK_DB.donations.find((d) => d.publicAccessCode === code);
      const comp = donation?.components.find((c) => c.id === compId);
      if (comp && comp.status === "Available") {
        comp.status = "Transfused";
        comp.storageLocation = "Изпратена";
        comp.hospitalCity = donation.centerCity;
        comp.transfusedAt = new Date().toISOString().slice(0, 10);
        renderInventoryData(computeMockInventory());
        renderDonationResult(code);

        showToast(
          donation.smsOptIn
            ? `SMS в опашката: „Благодарим Ви! Вашият компонент (${comp.componentType}) току-що помогна на пациент.“`
            : "Симулираното преливане е записано. Включете известията по-долу за тест."
        );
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
            showToast(result.error || "Неуспешна проверка на телефона.");
            return;
          }
          await renderDonationResult(code);
          showToast("SMS известията са включени в Supabase!");
        } catch (err) {
          showToast(err.message || "Заявката не успя.");
        }
        return;
      }

      const donation = MOCK_DB.donations.find((d) => d.publicAccessCode === code);
      if (!donation) return;

      if (last4 !== donation.phoneLast4) {
        showToast(`Неуспешна проверка на телефона. (Демо подсказка: последните 4 цифри са ${donation.phoneLast4})`);
        return;
      }

      donation.smsOptIn = true;
      renderDonationResult(code);
      showToast("SMS известията са включени за това дарение!");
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
