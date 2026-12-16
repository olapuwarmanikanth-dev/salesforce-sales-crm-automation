// Jest mock for lightning/navigation that records the last Navigate call.
export const CurrentPageReference = jest.fn();

let navigateCalledWith = {};

export const getNavigateCalledWith = () => navigateCalledWith;

export const NavigationMixin = (Base) => {
  return class extends Base {
    [NavigationMixin.Navigate](pageReference, replace) {
      navigateCalledWith = { pageReference, replace };
    }
    [NavigationMixin.GenerateUrl](pageReference) {
      navigateCalledWith = { pageReference };
      return Promise.resolve("https://example.invalid");
    }
  };
};
NavigationMixin.Navigate = Symbol("Navigate");
NavigationMixin.GenerateUrl = Symbol("GenerateUrl");
