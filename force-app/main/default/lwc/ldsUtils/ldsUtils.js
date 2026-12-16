/**
 * Turns Apex / UI API / JS errors into readable messages.
 * @param {*} errors a single error or an array of errors
 * @returns {string[]} messages
 */
export function reduceErrors(errors) {
  const list = Array.isArray(errors) ? errors : [errors];
  return list
    .filter((error) => !!error)
    .map((error) => {
      if (Array.isArray(error.body)) {
        return error.body.map((e) => e.message);
      }
      if (error.body && typeof error.body.message === "string") {
        return error.body.message;
      }
      if (typeof error.message === "string") {
        return error.message;
      }
      return error.statusText || "Unknown error";
    })
    .reduce((all, message) => all.concat(message), [])
    .filter((message) => !!message);
}
