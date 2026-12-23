// Forwards CloudWatch alarms from SNS to a text message via Twilio. Uses fetch
// and the AWS SDK bundled with the Lambda runtime, so there is no build step.
import { GetParametersCommand, SSMClient } from "@aws-sdk/client-ssm";

const ssm = new SSMClient({});
const MAX_LENGTH = 300;

async function loadConfig() {
  const prefix = process.env.SSM_PREFIX;
  const names = ["twilio_account_sid", "twilio_api_key_sid", "twilio_api_key_secret", "from", "to"];
  const { Parameters, InvalidParameters } = await ssm.send(
    new GetParametersCommand({ Names: names.map((name) => prefix + name), WithDecryption: true }),
  );
  if (InvalidParameters.length > 0) {
    throw new Error(`Missing SSM parameters: ${InvalidParameters.join(", ")}`);
  }
  return Object.fromEntries(Parameters.map(({ Name, Value }) => [Name.slice(prefix.length), Value]));
}

// Returns null for notifications that shouldn't be texted (alarm cleared, etc.)
function messageBody({ Subject, Message }) {
  let alarm;
  try {
    alarm = JSON.parse(Message);
  } catch {
    return Subject || Message;
  }
  if (alarm.NewStateValue && alarm.NewStateValue !== "ALARM") return null;
  if (!alarm.AlarmName) return Subject || Message;
  return `ALARM: ${alarm.AlarmName}. ${alarm.NewStateReason ?? ""}`.trim();
}

export async function handler(event) {
  for (const record of event.Records) {
    const body = messageBody(record.Sns);
    if (body === null) continue;

    const config = await loadConfig();
    // A Messaging Service SID (MG...) and a plain phone number use different fields
    const sender = config.from.startsWith("MG") ? "MessagingServiceSid" : "From";
    const credentials = Buffer.from(`${config.twilio_api_key_sid}:${config.twilio_api_key_secret}`);

    const response = await fetch(
      `https://api.twilio.com/2010-04-01/Accounts/${config.twilio_account_sid}/Messages.json`,
      {
        method: "POST",
        headers: { Authorization: `Basic ${credentials.toString("base64")}` },
        body: new URLSearchParams({
          To: config.to,
          [sender]: config.from,
          Body: body.slice(0, MAX_LENGTH),
        }),
      },
    );
    // Throwing makes Lambda retry the delivery
    if (!response.ok) {
      throw new Error(`Twilio returned ${response.status}: ${await response.text()}`);
    }
  }
}
